defmodule Wotex.Streams.Lifecycle do
  @moduledoc false

  alias Wotex.Streams.{Authority, Budget, Ledger, Port, Schema, Worker}

  @valid %{
    "open" => ["preparing"],
    "start" => ["ready"],
    "pause" => ["active"],
    "resume" => ["ready"],
    "stop" => ["active"],
    "status" => ["ready", "active"],
    "renew" => ["ready", "active"]
  }

  @doc false
  @spec run(map(), map(), integer()) :: tuple()
  def run(state, original, deadline) do
    case Ledger.lookup(state, original) do
      {:retained, outcome} -> {:reply, outcome, state}
      :new -> execute(state, original, deadline)
      error -> {:reply, error, state}
    end
  end

  defp execute(state, original, deadline) do
    op = original["operation"]
    requested = String.to_integer(original["deadline_us"])

    case allowed(state, op, original) do
      :ok ->
        case authorize(state, op, deadline, requested, original) do
          {:ok, checked} -> dispatch(op, checked, original)
          {:error, %{"code" => "deadline"}} = e -> retain(state, original, e)
          error -> retire(state, original, error)
        end

      error ->
        retain(state, original, error)
    end
  end

  defp allowed(state, op, original) do
    preview = preview(state, op, original)

    cond do
      not Budget.fits?(preview, state.options.limits) ->
        Schema.error("capacity")

      op == "close" ->
        :ok

      op != "renew" and op not in state.options.profile.operations ->
        Schema.error("unsupported_operation")

      state.status["state"] not in @valid[op] ->
        Schema.error("unsupported_operation")

      op == "resume" and not state.paused ->
        Schema.error("unsupported_operation")

      op in ["pause", "stop"] and map_size(state.pending) > 0 ->
        Schema.error("capacity")

      true ->
        :ok
    end
  end

  # Pause and stop replace only fixed-width epochs in the ready template.
  # Use the result's actual state and disposition before any handoff.
  defp preview(state, op, original) when op in ["open", "pause", "stop"],
    do: Ledger.result(state.options.initial_status, original, "reported", nil)

  defp preview(state, op, original) when op in ["start", "resume"],
    do: Ledger.result(Map.put(state.status, "state", "active"), original, "reported", nil)

  defp preview(state, "close", original),
    do: Ledger.result(Map.put(state.status, "state", "closed"), original, "closed", nil)

  defp preview(state, _, original), do: Ledger.result(state.status, original, "reported", nil)

  defp authorize(state, "close", deadline, requested, _) do
    Authority.close_clock(state, deadline, requested)
  end

  defp authorize(state, op, deadline, requested, original) do
    ms =
      case op do
        "open" -> state.options.lease_ms
        "renew" -> original["payload"]["lease_ms"]
        _ -> 0
      end

    Authority.check(state, op, deadline, requested, ms)
  end

  defp dispatch("open", state, original) do
    case Port.call(state, :prepare, original, state.status) do
      {:ok, prepared} -> open(%{state | handle: prepared, opened: true}, original)
      error -> retire(state, original, error)
    end
  end

  defp dispatch("renew", state, original), do: report(state, original)

  defp dispatch("close", state, original) do
    status = Map.put(state.status, "state", "closed")

    result =
      case Port.close(state, original) do
        :ok -> {:ok, Ledger.result(status, original, "closed", nil)}
        error -> error
      end

    {:stop, :normal, result, %{state | opened: false}}
  end

  defp dispatch("status", state, original) do
    case Port.status(state, original) do
      {:ok, status} -> complete(%{state | status: status}, original)
      error -> retire(state, original, error)
    end
  end

  defp dispatch(op, state, original) do
    with {:ok, target} <- target(state, op),
         {:ok, checked} <- recheck(state, original),
         {:ok, _} <- Port.transition(checked, original, target) do
      sequences = if op in ["pause", "stop"], do: %{}, else: state.sequences
      complete(%{checked | status: target, sequences: sequences, paused: op == "pause"}, original)
    else
      error -> retire(state, original, error)
    end
  end

  defp open(state, original) do
    with {:ok, checked} <- recheck(state, original),
         {:ok, handle} <- Port.call(checked, :open, original, state.options.initial_status) do
      complete(%{checked | handle: handle, status: state.options.initial_status}, original)
    else
      error -> retire(state, original, error)
    end
  end

  defp recheck(state, original) do
    Authority.check(state, original["operation"], state.cutoff, state.due, 0)
  end

  defp complete(state, original) do
    case recheck(state, original) do
      {:ok, checked} -> report(checked, original)
      error -> retire(state, original, error)
    end
  end

  defp report(state, original) do
    result = Ledger.result(state.status, original, "reported", nil)

    if Budget.fits?(result, state.options.limits),
      do: retain(state, original, {:ok, result}),
      else: retire(state, original, Schema.error("capacity"))
  end

  defp retain(state, original, outcome),
    do: {:reply, outcome, Ledger.record(state, original, outcome)}

  defp retire(state, original, error) do
    cleanup = Port.close(state, original)
    {:stop, :normal, if(cleanup == :ok, do: error, else: cleanup), %{state | opened: false}}
  end

  defp target(state, op) when op in ["start", "resume"] do
    {:ok, Map.put(state.status, "state", "active")}
  end

  defp target(state, _) do
    prior = Enum.map(state.status["streams"], & &1["stream_epoch"])

    case Worker.run(state.cutoff, state.monitors, fn -> state.options.next_epochs.(prior) end) do
      {:done, next} ->
        if fresh?(prior, next) do
          streams =
            Enum.zip_with(
              state.options.initial_status["streams"],
              next,
              &Map.put(&1, "stream_epoch", &2)
            )

          {:ok, Map.put(state.options.initial_status, "streams", streams)}
        else
          Schema.error("stale_epoch")
        end

      _ ->
        Schema.error("source_lost")
    end
  end

  defp fresh?([], []), do: true

  defp fresh?([old | rest], [id | tail]) when is_binary(id) and byte_size(id) == 32 and id > old,
    do: Regex.match?(~r/\A[0-9a-f]{32}\z/, id) and fresh?(rest, tail)

  defp fresh?(_, _), do: false
end
