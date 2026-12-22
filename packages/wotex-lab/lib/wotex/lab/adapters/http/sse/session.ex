# Compiled only when the optional package behind this seam is present;
# the base package stays usable without it.
if Code.ensure_loaded?(Wotex.Binding.HTTP.Client) do
  defmodule Wotex.Lab.Adapters.HTTP.SSE.Session do
    @moduledoc """
    A process that receives one stream of events.

    `open/4` starts it, linked to the subscription, and waits for the first answer. After that, each event goes to the
    subscription.

    If the server stops or sends something wrong, the process ends, and the subscription reports `:transport_down`. It does not
    connect again: your supervisor decides that, and then the password is asked for again. The process does not keep it.
    """

    alias Wotex.Lab.Adapters.HTTP.SSE.Parser
    alias Wotex.Lab.Telemetry

    @doc "Opens a stream and waits up to `timeout` milliseconds for the handshake."
    @spec open(keyword(), pid(), keyword(), timeout()) ::
            {:ok, pid(), non_neg_integer(), [{String.t(), String.t()}]} | {:error, term()}
    def open(request_options, owner, parser_options, timeout) when is_pid(owner) do
      parent = self()
      session = spawn_link(fn -> connect(parent, owner, request_options, parser_options) end)
      monitor = Process.monitor(session)

      result =
        receive do
          {:sse_handshake, ^session, {:ok, status, headers}} -> {:ok, session, status, headers}
          {:sse_handshake, ^session, {:error, reason}} -> {:error, reason}
          {:DOWN, ^monitor, :process, ^session, _} -> {:error, :connect_failed}
        after
          timeout -> give_up(session, monitor)
        end

      Process.demonitor(monitor, [:flush])
      result
    end

    # The answer can arrive just before the session is stopped. It must not stay in the
    # mailbox of the caller.
    defp give_up(session, monitor) do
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

      {:error, :timeout}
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
      case Req.request(Keyword.put(request_options, :into, :self)) do
        {:ok,
         %Req.Response{status: status, headers: headers, body: %Req.Response.Async{}} =
             response} ->
          send(parent, {:sse_handshake, self(), {:ok, status, flatten(headers)}})

          if status == 200 do
            loop(response, owner, Parser.new(parser_options))
          else
            _ = Req.cancel_async_response(response)
            exit(:normal)
          end

        {:ok, %Req.Response{status: status, headers: headers}} ->
          send(parent, {:sse_handshake, self(), {:ok, status, flatten(headers)}})
          exit(:normal)

        {:error, %{reason: :timeout}} ->
          send(parent, {:sse_handshake, self(), {:error, :timeout}})
          exit(:normal)

        {:error, _} ->
          send(parent, {:sse_handshake, self(), {:error, :connect_failed}})
          exit(:normal)
      end
    end

    defp loop(response, owner, parser) do
      receive do
        {:close, from} ->
          _ = Req.cancel_async_response(response)
          send(from, {:closed, self()})
          exit(:normal)

        message ->
          case Req.parse_message(response, message) do
            {:ok, chunks} -> handle_chunks(chunks, response, owner, parser)
            :unknown -> loop(response, owner, parser)
            {:error, _} -> exit({:shutdown, :stream_failed})
          end
      end
    end

    defp handle_chunks([], response, owner, parser), do: loop(response, owner, parser)

    defp handle_chunks([{:data, bytes} | rest], response, owner, parser) do
      Telemetry.event(:sse, :parse, %{bytes: byte_size(bytes)}, %{profile: :http})

      case Parser.feed(parser, bytes) do
        {:ok, events, next_parser} ->
          Enum.each(events, &send(owner, {:wotex_transport_frame, &1}))
          handle_chunks(rest, response, owner, next_parser)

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

    defp handle_chunks([_ | rest], response, owner, parser),
      do: handle_chunks(rest, response, owner, parser)

    defp flatten(headers) when is_map(headers) do
      Enum.flat_map(headers, fn {name, values} -> Enum.map(List.wrap(values), &{name, &1}) end)
    end
  end
end
