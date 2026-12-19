defmodule Wotex.Streams.Port do
  @moduledoc false

  alias Wotex.Streams.{Budget, Ledger, Result, Schema, Status, Worker}

  @doc false
  @spec call(map(), atom(), map() | nil, map()) :: term()
  def call(state, operation, original, status) do
    {module, private} = state.options.binding

    context = %{
      session: self(),
      original: original,
      status: status,
      deadline_us: state.due,
      operation: Atom.to_string(operation),
      local_only: operation == :close
    }

    callback = fn ->
      case operation do
        :prepare -> module.prepare(private, state.options.descriptor, context)
        :open -> module.open(state.handle, original, context)
        :control -> module.control(state.handle, original, context)
        :status -> module.status(state.handle, context)
        :close -> module.close(state.handle, context)
      end
    end

    invoke(state, callback)
  end

  @doc false
  @spec send_frame(map(), map()) :: :ok | {:error, map()}
  def send_frame(state, frame) do
    {module, _} = state.options.binding

    context = %{
      session: self(),
      original: nil,
      status: state.status,
      deadline_us: state.due,
      operation: "send",
      local_only: false
    }

    size = byte_size(frame["payload"])

    case invoke(state, fn -> module.send_frame(state.handle, frame, context) end) do
      {:ok, ^size} -> :ok
      {:ok, _} -> Schema.error("protocol_error")
      failure -> failure
    end
  end

  defp invoke(state, callback) do
    case Worker.run(state.cutoff, state.monitors, callback) do
      {:done, {:ok, value}} ->
        {:ok, value}

      {:done, {:error, error}} ->
        case Schema.validate("error", error, state.options.limits) do
          {:ok, _} -> {:error, error}
          _ -> Schema.error("protocol_error")
        end

      :lost ->
        Schema.error("source_lost")

      :timeout ->
        Schema.error("unknown_handoff")

      _ ->
        Schema.error("protocol_error")
    end
  end

  @doc false
  @spec transition(map(), map(), map()) :: {:ok, map()} | {:error, map()}
  def transition(state, original, target) do
    with {:ok, result} <- call(state, :control, original, target) do
      if result === Ledger.result(target, original, "reported", nil) and
           match?(
             {:ok, _},
             Result.new(result, original, state.options.descriptor, state.options.limits)
           ),
         do: {:ok, result},
         else: Schema.error("protocol_error")
    end
  end

  @doc false
  @spec status(map(), map()) :: {:ok, map()} | {:error, map()}
  def status(state, original) do
    with {:ok, status} <- call(state, :status, original, state.status) do
      if match?({:ok, _}, Status.new(status, state.options.descriptor, state.options.limits)) and
           fixed(status) === fixed(state.status),
         do: {:ok, Budget.detach(status)},
         else: Schema.error("protocol_error")
    end
  end

  defp fixed(status) do
    Map.update!(status, "streams", fn streams ->
      Enum.map(streams, &Map.drop(&1, ~w(delivery remote_tail clock_correlation_ref)))
    end)
  end

  @doc false
  @spec close(map(), map() | nil) :: :ok | {:error, map()}
  def close(%{opened: false}, _), do: :ok

  def close(state, original) do
    timeout = state.options.limits["cleanup_ms"] * 1000
    target = Map.put(state.status, "state", "closed")

    now = Worker.now()

    cutoff =
      if original && original["operation"] == "close",
        do: min(now + timeout, state.cutoff),
        else: now + timeout

    # Local release must still run after one or more monitored roles disappear.
    state = %{state | monitors: %{}, cutoff: cutoff, due: state.time + (cutoff - now)}

    original =
      original ||
        %{
          "request_id" => "local-release",
          "request_sequence" => Integer.to_string(max(state.watermark, 1))
        }

    case call(state, :close, original, target) do
      {:ok, result} ->
        if result === Ledger.result(target, original, "closed", nil),
          do: :ok,
          else: Schema.error("cleanup_unconfirmed")

      _ ->
        Schema.error("cleanup_unconfirmed")
    end
  end
end
