defmodule Wotex.Streams.Session do
  @moduledoc """
  A process that receives or sends one stream within its limits.

  Add it to your supervisor with `child_spec/1`. It is not restarted automatically, because a stream cannot
  simply continue. Starting it only checks the options; the `open` message connects it to the source.

  | Who | Can |
  | --- | --- |
  | The owner | Send control messages and frames |
  | The producer | Supply received frames |
  | The receiver | Get the frames |

  The receiver gets `{:wotex_frame, session, token, frame}` and must call `release/2` when it is done. Until
  then the frame counts towards the limits. This prevents a slow receiver from filling the memory. Too many
  calls at the same time get an error about capacity.

  If closing fails, the source stays locked. Check it yourself before you use it again.
  """
  use GenServer

  alias Wotex.Streams.{
    Admission,
    Authority,
    Budget,
    Control,
    Delivery,
    Frame,
    Lifecycle,
    Port,
    Schema,
    Sendspin,
    WebRTC,
    Worker
  }

  alias Wotex.Streams.RTP.{Packet, Receiver}

  @type reply :: :ok | {:ok, map()} | {:error, Wotex.Streams.error()}

  @doc "Returns a child specification for one session. It is not restarted."
  @spec child_spec(term()) :: Supervisor.child_spec()
  def child_spec(options) do
    %{
      id: make_ref(),
      start: {__MODULE__, :start_link, [options]},
      restart: :temporary,
      shutdown: 2000
    }
  end

  @doc "Starts a linked session in preparing state without calling the binding."
  @spec start_link(term()) :: GenServer.on_start()
  def start_link(options) do
    case Admission.check(options) do
      :ok -> GenServer.start_link(__MODULE__, detach_options(options))
      error -> error
    end
  end

  defp detach_options(options) do
    descriptor = Budget.detach(options.descriptor)

    %{
      options
      | descriptor: descriptor,
        profile: %{options.profile | descriptor: descriptor},
        initial_status: Budget.detach(options.initial_status),
        basis: Budget.detach(options.basis)
    }
  end

  @doc "Submits one complete control original, with no automatic retries."
  @spec control(term(), term()) :: reply()
  def control(pid, original), do: submit(pid, :control, original)

  @doc "Gives an incoming frame to the session, if there is room."
  @spec ingest(term(), term()) :: reply()
  def ingest(pid, frame), do: submit(pid, :receive, frame)

  @doc "Hands an outgoing frame to the selected binding at most once."
  @spec send_frame(term(), term()) :: reply()
  def send_frame(pid, frame), do: submit(pid, :send, frame)

  @doc "Says that the receiver is done with a frame, so that its room is free again."
  @spec release(term(), term()) :: reply()
  def release(pid, token), do: submit(pid, :release, token)

  defp submit(pid, op, value) when is_pid(pid) and node(pid) == node() do
    started = Worker.now()

    with {{:dictionary, __MODULE__}, %{roles: roles} = config} <-
           :erlang.process_info(pid, {:dictionary, __MODULE__}),
         true <- roles[op] == self(),
         :ok <- validate(config, op, value) do
      call(pid, config, op, value, started)
    else
      false -> Schema.error("unauthorized")
      {:error, _} = failure -> failure
      _ -> Schema.error("stale_epoch")
    end
  rescue
    ArgumentError -> Schema.error("stale_epoch")
  end

  defp submit(_, _, _), do: Schema.error("invalid_input")

  defp call(pid, c, op, value, started) do
    ms =
      if op == :control and value["operation"] == "open",
        do: c.limits["startup_ms"],
        else: c.limits["control_ms"]

    deadline = started + ms * 1000
    ticket = {:slot, self(), make_ref(), deadline}

    if :ets.insert_new(c.table, ticket) do
      GenServer.call(pid, {ticket, op, detach(op, value)}, ms + c.limits["cleanup_ms"] + 10)
    else
      Schema.error("capacity")
    end
  catch
    :exit, {:timeout, _} -> Schema.error("unknown_handoff")
    :exit, _ -> Schema.error("source_lost")
  end

  # The ledger and receiver mailbox must not retain an entire input buffer.
  defp detach(:control, original), do: Budget.detach(original)

  defp detach(:receive, {:packet, kind, packet, peer, epoch, receipt}),
    do: {:packet, kind, :binary.copy(packet), :binary.copy(peer), epoch, receipt}

  defp detach(:receive, {:sendspin, body, connection, epoch, receipt}) do
    {:sendspin, :binary.copy(body), Budget.detach(connection), Budget.detach(epoch),
     Budget.detach(receipt)}
  end

  defp detach(op, frame) when op in [:send, :receive],
    do: Map.update!(frame, "payload", &:binary.copy/1)

  defp detach(_, value), do: value

  defp validate(_, :release, ref) when is_reference(ref), do: :ok
  defp validate(_, :release, _), do: Schema.error("invalid_input")
  defp validate(c, :control, value), do: validated(Control.new(value, c.limits))
  defp validate(%{ingress: :rtp} = c, :receive, value), do: Packet.validate(value, c.limits)

  defp validate(%{ingress: :sendspin} = c, :receive, value),
    do: Sendspin.Packet.validate(value, c.limits)

  defp validate(%{ingress: :camera}, :receive, _), do: Schema.error("unsupported_operation")
  defp validate(c, _, value), do: validated(Frame.new(value, c.descriptor, c.limits))
  defp validated({:ok, _}), do: :ok
  defp validated(error), do: error

  defp ingress({Wotex.Streams.LiveCamera.Receiver, _}), do: :camera
  defp ingress({Receiver, _}), do: :rtp
  defp ingress({Sendspin.Receiver, _}), do: :sendspin
  defp ingress(_), do: :frame

  @impl GenServer
  def init(options) do
    Process.flag(:trap_exit, true)

    case Wotex.Streams.LiveCamera.attach(options) do
      {:ok, options} -> initialize(options)
      {:error, error} -> {:stop, error}
    end
  end

  defp initialize(options) do
    options =
      options
      |> WebRTC.attach(self())
      |> Sendspin.attach(self())

    roles = %{
      control: options.owner,
      send: options.owner,
      receive: options.producer,
      release: options.receiver
    }

    monitors =
      roles
      |> Map.values()
      |> Enum.uniq()
      |> Map.new(&{Process.monitor(&1), &1})

    table = :ets.new(__MODULE__, [:set, :public])

    meta = %{
      ingress: ingress(options.binding),
      roles: roles,
      limits: options.limits,
      descriptor: options.descriptor,
      table: table
    }

    Process.put(__MODULE__, meta)
    schedule(options)

    {:ok,
     %{
       options: options,
       monitors: monitors,
       meta: meta,
       status: Map.put(options.initial_status, "state", "preparing"),
       opened: false,
       paused: false,
       handle: nil,
       time: nil,
       due: nil,
       cutoff: nil,
       lease: nil,
       records: %{},
       watermark: 0,
       sequences: %{},
       pending: %{},
       bytes: 0
     }}
  end

  @impl GenServer
  def handle_call({{:slot, caller, _, deadline} = ticket, op, value}, {caller, _}, state) do
    result =
      cond do
        :ets.lookup(state.meta.table, :slot) !== [ticket] or state.meta.roles[op] != caller ->
          {:reply, Schema.error("unauthorized"), state}

        deadline <= Worker.now() ->
          {:reply, Schema.error("deadline"), state}

        true ->
          dispatch(
            state,
            op,
            value,
            min(deadline, Worker.now() + state.options.limits["guard_poll_ms"] * 1000)
          )
      end

    :ets.delete_object(state.meta.table, ticket)
    result
  end

  def handle_call(_, _, state), do: {:reply, Schema.error("invalid_input"), state}

  defp dispatch(state, :control, original, deadline) do
    case Control.new(original, state.options.limits) do
      {:ok, _} -> Lifecycle.run(state, original, deadline)
      error -> {:reply, error, state}
    end
  end

  defp dispatch(state, :release, token, _) do
    case Delivery.release(state, token) do
      {:ok, state} ->
        Wotex.Streams.LiveCamera.Receiver.credit(state, :release)
        {:reply, :ok, state}

      error ->
        {:reply, error, state}
    end
  end

  defp dispatch(%{meta: %{ingress: :rtp}} = state, :receive, value, deadline),
    do: Receiver.receive_packet(state, value, deadline)

  defp dispatch(%{meta: %{ingress: :sendspin}} = state, :receive, value, deadline),
    do: Sendspin.Receiver.receive_chunk(state, value, deadline)

  defp dispatch(state, op, frame, deadline) do
    case Delivery.admit(state, frame, op) do
      {:ok, stream} ->
        deliver(state, op, frame, stream, deadline)

      {:error, %{"code" => "original_retired"}} = error ->
        {:reply, error, Delivery.retired(state, frame, op)}

      error ->
        {:reply, error, state}
    end
  end

  defp deliver(state, op, frame, stream, deadline) do
    with {:ok, checked} <- Authority.check(state, Atom.to_string(op), deadline, nil, 0),
         {:ok, checked} <- handoff(checked, op, frame) do
      {:reply, :ok, Delivery.accept(checked, stream, frame, op)}
    else
      error -> {:stop, :normal, error, state}
    end
  end

  defp handoff(state, :receive, _), do: {:ok, state}

  defp handoff(state, :send, frame) do
    with :ok <- Port.send_frame(state, frame) do
      Authority.check(state, "send", state.cutoff, state.due, 0)
    end
  end

  @impl GenServer
  def handle_info({:camera, token, item}, %{handle: %{camera_token: token}} = state) do
    case Wotex.Streams.LiveCamera.Receiver.receive_item(state, item) do
      {:ok, updated} -> {:noreply, updated}
      {:error, error} -> lost(state, error)
    end
  end

  def handle_info(:poll, state) do
    sweep(state.meta.table)
    schedule(state.options)

    if state.opened do
      deadline = Worker.now() + state.options.limits["guard_poll_ms"] * 1000

      case Authority.check(state, "poll", deadline, nil, 0) do
        {:ok, checked} -> {:noreply, checked}
        {:error, error} -> lost(state, error)
      end
    else
      {:noreply, state}
    end
  end

  def handle_info({:DOWN, ref, :process, pid, _}, %{monitors: monitors} = state)
      when :erlang.map_get(ref, monitors) == pid,
      do: lost(state, %{"code" => "source_lost", "path" => []})

  def handle_info(_, state), do: {:noreply, state}

  defp sweep(table) do
    case :ets.lookup(table, :slot) do
      [{:slot, _, _, deadline} = ticket] ->
        if Worker.now() >= deadline, do: :ets.delete_object(table, ticket)

      _ ->
        :ok
    end
  end

  defp schedule(options), do: Process.send_after(self(), :poll, options.limits["guard_poll_ms"])

  defp lost(state, error) do
    send(state.options.owner, {:wotex_stream_lost, self(), error})
    {:stop, :normal, state}
  end

  @impl GenServer
  def terminate(_, state) do
    case Port.close(state, nil) do
      :ok -> :ok
      {:error, error} -> send(state.options.owner, {:wotex_stream_lost, self(), error})
    end
  end

  @impl GenServer
  def format_status(status), do: Map.new(status, fn {key, _} -> {key, :redacted} end)
end
