defmodule Wotex.Streams.LiveCamera.Producer do
  @moduledoc false

  use GenServer

  alias Wotex.Streams.LiveCamera.{Socket, Wire}
  alias Wotex.Streams.{Schema, Worker}
  alias Wotex.Streams.SecureCamera.Route

  @doc false
  @spec start_link(term()) :: GenServer.on_start()
  def start_link(%{owner: owner, id: id} = input)
      when map_size(input) == 2 and is_pid(owner) and node(owner) == node() and
             is_binary(id) and byte_size(id) == 32 do
    if Process.alive?(owner) and Regex.match?(~r/\A[0-9a-f]{32}\z/, id),
      do: GenServer.start_link(__MODULE__, input),
      else: Schema.error("invalid_input")
  end

  def start_link(_), do: Schema.error("invalid_input")

  @doc false
  @spec bind(map(), map(), reference()) :: :ok | {:error, map()}
  def bind(o, route, token) do
    opts = Map.take(o, [:owner, :basis, :clock, :clock_epoch, :guard, :limits])
    GenServer.call(o.producer, {:bind, o.descriptor["id"], opts, route, token}, 1000)
  catch
    :exit, _ -> Schema.error("source_lost")
  end

  @impl GenServer
  def init(input) do
    # Worker cancellation kills the linked helper. Stay alive to release
    # the socket and reply to the session's local cleanup request.
    Process.flag(:trap_exit, true)
    ref = Process.monitor(input.owner)
    {:ok, %{id: input.id, owner: input.owner, phase: :dormant, roles: %{ref => input.owner}}}
  end

  @impl GenServer
  def handle_call({:bind, id, %{owner: owner} = opts, route, token}, {pid, _}, %{
        id: id,
        owner: owner,
        roles: roles,
        phase: :dormant
      }) do
    roles = Map.put(roles, Process.monitor(pid), pid)

    {packet_limit, buffer_limit} =
      if match?(%Route{}, route), do: {1500, 32_768}, else: {1200, 8192}

    {:reply, :ok,
     %{
       phase: :bound,
       roles: roles,
       options: opts,
       route: route,
       token: token,
       session: pid,
       socket: nil,
       camera: nil,
       expires: nil,
       buffer: "",
       waiting: false,
       credit: packet_limit - 12,
       packet_limit: packet_limit,
       buffer_limit: buffer_limit,
       stall: nil,
       count: 0,
       armed: false,
       first: nil,
       receipt: nil
     }}
  end

  def handle_call({:bind, _, _, _, _}, _, s), do: {:reply, Schema.error("stale_basis"), s}

  def handle_call({token, "close", _}, _, %{token: token} = s) do
    Socket.close(s)
    {:stop, :normal, :ok, %{s | socket: nil}}
  end

  def handle_call({token, op, due}, {caller, _}, %{token: token} = s) do
    limit = if op == "open", do: 5000, else: 2000
    deadline = Worker.now() + limit * 1000
    action = %{op: op, due: due, deadline: deadline, caller: caller}

    case perform(s, action) do
      {:opened, reply, next} -> {:reply, reply, next}
      {:ok, next} -> {:reply, :ok, next}
      {:error, _} = failure -> {:reply, failure, s}
    end
  end

  def handle_call(_, _, s), do: {:reply, Schema.error("unauthorized"), s}

  defp perform(%{phase: :bound} = s, %{op: "open"} = action) do
    with :ok <- authorize(s, action),
         {:ok, socket} <- Socket.connect(s, action, remaining(action)) do
      open(%{s | socket: socket}, action)
    end
  end

  defp perform(%{phase: :ready} = s, %{op: "start"} = action) do
    with {:ok, first, buffer} <- exchange(s, 3, action) do
      send(self(), :drive)
      expires = min(s.expires, Worker.now() + 10_000_000)
      Process.send_after(self(), :expire, 10_000)
      {:ok, %{s | phase: :active, first: first, buffer: buffer, expires: expires}}
    end
  end

  defp perform(%{phase: :active} = s, %{op: "stop"} = action) do
    with :ok <- Socket.activate(s, false),
         {:ok, nil, ""} <- exchange(s, 4, action) do
      Socket.close(s)
      {:ok, %{s | phase: :stopped, socket: nil, buffer: ""}}
    else
      {:error, %{} = error} -> {:error, error}
      _ -> Schema.error("source_lost")
    end
  end

  defp perform(_, _), do: Schema.error("unsupported_operation")

  defp open(s, action) do
    with {:ok, nil, ""} <- exchange(s, 1, action),
         since <- Worker.now(),
         {:ok, setup, ""} <- exchange(s, 2, action),
         {camera, seconds, reply} <- setup(setup),
         expires <- since + seconds * 1_000_000,
         true <- expires > Worker.now() do
      Process.send_after(self(), :expire, max(0, div(expires - Worker.now(), 1000)))
      {:opened, reply, %{s | phase: :ready, camera: camera, expires: expires}}
    else
      error ->
        Socket.close(s)
        if error == false, do: Schema.error("deadline"), else: error
    end
  end

  defp setup({camera, seconds}), do: {camera, seconds, :ok}
  defp setup({camera, seconds, ssrc}), do: {{camera, seconds}, seconds, {:ok, ssrc}}

  defp authorize(s, a) do
    o = s.options
    cutoff = min(a.deadline, Worker.now() + o.limits["guard_poll_ms"] * 1000)

    with {:done, {:ok, basis, until}} <- Worker.run(cutoff, %{}, fn -> o.guard.(a.op) end),
         true <- basis === o.basis and is_integer(until),
         {:done, {epoch, time}} when epoch == o.clock_epoch and is_integer(time) <-
           Worker.run(cutoff, %{}, o.clock),
         true <- time < min(until, a.due) and live?(s, a) do
      :ok
    else
      _ -> Schema.error("unauthorized")
    end
  end

  defp live?(s, a) do
    Process.alive?(a.caller) and Process.alive?(s.session) and Process.alive?(s.options.owner) and
      remaining(a) > 0 and (s.expires == nil or Worker.now() < s.expires)
  end

  defp exchange(s, seq, action) do
    cutoff = min(action.deadline, Worker.now() + s.options.limits["guard_poll_ms"] * 1000)

    with :ok <- authorize(s, action),
         {:ok, bytes} <- Socket.request(s, seq, cutoff),
         {:ok, pending, count} <- Socket.pending(s, seq),
         :ok <- after_resolution(s, action) do
      case Socket.write(s, bytes) do
        :ok -> receive_response(%{s | count: count}, seq, action, pending)
        _ -> Schema.error("unknown_handoff")
      end
    end
  end

  defp after_resolution(%{route: %Route{}} = s, action), do: authorize(s, action)
  defp after_resolution(_, _), do: :ok

  defp receive_response(%{route: %Route{}} = s, 4, action, <<36, _::binary>> = data) do
    cond do
      not live?(s, action) -> Schema.error("unknown_handoff")
      byte_size(data) > s.buffer_limit -> Schema.error("protocol_error")
      s.count >= 512 -> Schema.error("capacity")
      true -> discard(s, action, data)
    end
  end

  defp receive_response(s, seq, action, data) do
    if live?(s, action) do
      case Socket.response(s, seq, data) do
        :more -> read_more(s, seq, action, data)
        result -> result
      end
    else
      Schema.error("unknown_handoff")
    end
  end

  defp discard(s, action, data) do
    case Wire.packet(data, s.packet_limit) do
      :more -> read_more(s, 4, action, data)
      {:ok, _, _, rest} -> receive_response(%{s | count: s.count + 1}, 4, action, rest)
      error -> error
    end
  end

  defp read_more(s, seq, action, data) do
    case Socket.read(s, min(50, remaining(action))) do
      {:ok, chunk} when byte_size(data) + byte_size(chunk) <= s.buffer_limit ->
        receive_response(s, seq, action, data <> chunk)

      {:ok, _} ->
        Schema.error("protocol_error")

      {:error, :timeout} ->
        receive_response(s, seq, action, data)

      _ ->
        Schema.error("unknown_handoff")
    end
  end

  defp remaining(a), do: max(0, div(a.deadline - Worker.now() + 999, 1000))

  @impl GenServer
  def handle_info({:DOWN, ref, :process, pid, _}, %{roles: roles} = s)
      when :erlang.map_get(ref, roles) == pid,
      do: {:stop, :normal, s}

  def handle_info({kind, sock, chunk}, %{socket: sock, phase: :active} = s)
      when kind in [:tcp, :ssl] do
    if byte_size(s.buffer) + byte_size(chunk) > s.buffer_limit do
      lost(s, "protocol_error")
    else
      drive(%{s | buffer: s.buffer <> chunk, armed: false, receipt: nil})
    end
  end

  def handle_info({closed, sock}, %{socket: sock} = s) when closed in [:tcp_closed, :ssl_closed],
    do: lost(s, if(s.buffer == "", do: "source_lost", else: "protocol_error"))

  def handle_info({error, sock, _}, %{socket: sock} = s) when error in [:tcp_error, :ssl_error],
    do: lost(s, "source_lost")

  def handle_info(:expire, %{phase: phase} = s) when phase in [:ready, :active],
    do: lost(s, "deadline")

  def handle_info(:drive, %{phase: :active} = s), do: drive(s)
  def handle_info({:stall, id}, %{stall: id, phase: :active} = s), do: lost(s, "capacity")

  def handle_info({:credit, token, reason, free}, %{phase: :active, token: token} = s) do
    drive(%{s | waiting: s.waiting and reason != :ack, credit: free})
  end

  def handle_info(_, state), do: {:noreply, state}

  defp drive(%{waiting: true} = s), do: {:noreply, s}
  defp drive(%{armed: true} = s), do: {:noreply, s}
  defp drive(%{credit: 0} = s), do: stall(s)

  defp drive(s) do
    case Wire.packet(s.buffer, s.packet_limit) do
      :more ->
        case Socket.activate(s, :once) do
          :ok -> {:noreply, %{s | armed: true, stall: nil}}
          _ -> lost(s, "source_lost")
        end

      {:ok, :rtp, packet, _} when byte_size(packet) - 12 > s.credit ->
        stall(s)

      {:ok, _, _, _} when s.count >= 512 ->
        lost(s, "capacity")

      {:ok, kind, packet, rest} ->
        submit(s, kind, packet, rest)

      _ ->
        lost(s, "protocol_error")
    end
  end

  defp submit(s, kind, packet, rest) do
    with true <- Worker.now() < s.expires,
         {:ok, receipt} <- receipt(s) do
      send(s.session, {:camera, s.token, {kind, :binary.copy(packet), receipt, s.first}})
      first = if kind == :rtp, do: nil, else: s.first

      {:noreply,
       %{
         s
         | waiting: true,
           count: s.count + 1,
           stall: nil,
           first: first,
           receipt: receipt,
           buffer: rest
       }}
    else
      false -> lost(s, "deadline")
      _ -> lost(s, "clock_lost")
    end
  end

  defp receipt(%{receipt: nil} = s) do
    o = s.options
    cutoff = Worker.now() + o.limits["guard_poll_ms"] * 1000

    case Worker.run(cutoff, %{}, o.clock) do
      {:done, {epoch, us}} when epoch == o.clock_epoch and is_integer(us) ->
        {:ok, %{"clock_epoch" => epoch, "monotonic_us" => to_string(us)}}

      _ ->
        :error
    end
  end

  defp receipt(s), do: {:ok, s.receipt}

  defp stall(%{stall: nil} = s) do
    ref = make_ref()
    Process.send_after(self(), {:stall, ref}, 1000)
    {:noreply, %{s | stall: ref}}
  end

  defp stall(s), do: {:noreply, s}

  defp lost(s, code) do
    Socket.close(s)
    send(s.session, {:camera, s.token, {:lost, code}})
    {:noreply, %{s | socket: nil, phase: :lost, buffer: ""}}
  end

  @impl GenServer
  def terminate(_, s), do: Socket.close(s)

  @impl GenServer
  def format_status(status), do: Map.new(status, fn {key, _} -> {key, :redacted} end)
end
