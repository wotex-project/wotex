# Compiled only when the optional package behind this seam is present;
# the base package stays usable without it.
if Code.ensure_loaded?(Wotex.Binding.HTTP.Client) do
  defmodule Wotex.Lab.Adapters.HTTP.SSE.Session do
    @moduledoc """
    A process that receives one stream of events.

    `open/4` starts a process linked to the caller. The receiver may be a
    separate process. If it exits, the connection closes even while the
    server is still preparing its first answer.

    If the server stops or sends something wrong, the process ends, and the subscription reports `:transport_down`. It does not
    connect again: your supervisor decides that, and then the password is asked for again. The process does not keep it.
    """

    alias Wotex.Lab.Adapters.HTTP.SSE.Parser
    alias Wotex.Lab.Telemetry

    @doc "Opens a stream and waits up to `timeout` milliseconds for the handshake."
    @spec open(keyword(), pid(), keyword(), timeout()) ::
            {:ok, pid(), non_neg_integer(), [{String.t(), String.t()}]} | {:error, term()}
    def open(request_options, owner, parser_options, timeout) when is_pid(owner) do
      if node(owner) == node() and not Process.alive?(owner) do
        {:error, :owner_down}
      else
        start(request_options, owner, parser_options, timeout)
      end
    end

    # Req can block waiting for the first response. The caller covers this
    # interval while the session's own monitor covers all subsequent reads.
    defp start(request_options, owner, parser_options, timeout) do
      parent = self()
      receiver = Process.monitor(owner)
      session = spawn_link(fn -> connect(parent, owner, request_options, parser_options) end)
      monitor = Process.monitor(session)

      result =
        receive do
          {:sse_handshake, ^session, {:ok, status, headers}} -> {:ok, session, status, headers}
          {:sse_handshake, ^session, {:error, reason}} -> {:error, reason}
          {:DOWN, ^receiver, :process, ^owner, _} -> give_up(session, monitor, :owner_down)
          {:DOWN, ^monitor, :process, ^session, _} -> {:error, :connect_failed}
        after
          timeout -> give_up(session, monitor, :timeout)
        end

      Process.demonitor(receiver, [:flush])
      Process.demonitor(monitor, [:flush])
      result
    end

    # The answer can arrive just before the session is stopped. It must not stay in the
    # mailbox of the caller.
    defp give_up(session, monitor, reason) do
      Process.unlink(session)
      Process.exit(session, :kill)

      receive do
        {:DOWN, ^monitor, :process, ^session, _} -> :ok
      end

      receive do
        {:sse_handshake, ^session, _} -> :ok
      after
        0 -> :ok
      end

      {:error, reason}
    end

    @doc "Stops receiving and ends the session. A session that has ended already is no error."
    @spec close(pid()) :: :ok
    def close(session) when is_pid(session) do
      monitor = Process.monitor(session)
      send(session, {:close, self()})

      receive do
        {:closed, ^session} -> :ok
        {:DOWN, ^monitor, :process, ^session, _} -> :ok
      after
        1_000 -> :ok
      end

      Process.demonitor(monitor, [:flush])
      :ok
    end

    defp connect(parent, owner, request_options, parser_options) do
      recipient = {owner, Process.monitor(owner)}
      {private, parser_options} = Keyword.pop(parser_options, :private_header)

      case Req.request(Keyword.put(request_options, :into, :self)) do
        {:ok,
         %Req.Response{status: status, headers: headers, body: %Req.Response.Async{}} =
             response} ->
          send(parent, {:sse_handshake, self(), {:ok, status, flatten(headers, private)}})

          if status == 200 do
            # Parsing and cancellation need only the async body. Drop the
            # handshake headers, including any echo of a private field.
            loop(%Req.Response{body: response.body}, recipient, Parser.new(parser_options))
          else
            _ = Req.cancel_async_response(response)
            exit(:normal)
          end

        {:ok, %Req.Response{status: status, headers: headers}} ->
          send(parent, {:sse_handshake, self(), {:ok, status, flatten(headers, private)}})
          exit(:normal)

        {:error, %{reason: :timeout}} ->
          send(parent, {:sse_handshake, self(), {:error, :timeout}})
          exit(:normal)

        {:error, _} ->
          send(parent, {:sse_handshake, self(), {:error, :connect_failed}})
          exit(:normal)
      end
    end

    defp loop(response, {owner, monitor} = recipient, parser) do
      receive do
        {:DOWN, ^monitor, :process, ^owner, _} ->
          _ = Req.cancel_async_response(response)
          :ok

        {:close, from} ->
          _ = Req.cancel_async_response(response)
          send(from, {:closed, self()})
          exit(:normal)

        message ->
          case Req.parse_message(response, message) do
            {:ok, chunks} -> handle_chunks(chunks, response, recipient, parser)
            :unknown -> loop(response, recipient, parser)
            {:error, _} -> exit({:shutdown, :stream_failed})
          end
      end
    end

    defp handle_chunks([], response, recipient, parser), do: loop(response, recipient, parser)

    defp handle_chunks([{:data, bytes} | rest], response, {owner, _} = recipient, parser) do
      Telemetry.event(:sse, :parse, %{bytes: byte_size(bytes)}, %{profile: :http})

      case Parser.feed(parser, bytes) do
        {:ok, events, next_parser} ->
          Enum.each(events, &send(owner, {:wotex_transport_frame, &1}))
          handle_chunks(rest, response, recipient, next_parser)

        {:error, error} ->
          Telemetry.event(:sse, :subscription, %{dropped: 1}, %{profile: :http})
          _ = Req.cancel_async_response(response)
          exit({:shutdown, error.code})
      end
    end

    defp handle_chunks([:done | _], response, _, _) do
      _ = Req.cancel_async_response(response)
      exit({:shutdown, :stream_ended})
    end

    defp handle_chunks([_ | rest], response, recipient, parser),
      do: handle_chunks(rest, response, recipient, parser)

    defp flatten(headers, private) when is_map(headers) do
      for {name, values} <- headers,
          String.downcase(name, :ascii) != private,
          value <- List.wrap(values),
          do: {name, value}
    end
  end
end
