defmodule Wotex.Streams.Delivery do
  @moduledoc false

  alias Wotex.Streams.{Frame, Schema}

  @max 18_446_744_073_709_551_615

  @doc false
  @spec admit(map(), map(), :receive | :send) :: {:ok, map()} | {:error, map()}
  def admit(state, frame, direction) do
    o = state.options

    with {:ok, frame} <- Frame.new(frame, o.descriptor, o.limits),
         :ok <- allowed(state, frame, direction),
         stream = Enum.find(state.status["streams"], &(&1["stream_id"] == frame["stream_id"])),
         :ok <- current(state, stream, frame, direction) do
      credit(state, stream, frame, direction)
    end
  end

  defp allowed(state, frame, direction) do
    o = state.options

    cond do
      state.status["state"] != "active" ->
        Schema.error("unsupported_operation")

      o.descriptor["direction"] not in ["duplex", Atom.to_string(direction)] ->
        Schema.error("unsupported_operation")

      frame["flags"] -- o.profile.flags != [] ->
        Schema.error("unsupported_format")

      frame["received_at"]["clock_epoch"] != o.clock_epoch ->
        Schema.error("clock_lost")

      true ->
        :ok
    end
  end

  defp current(state, stream, frame, direction) do
    key = {direction, frame["stream_id"]}

    cond do
      frame["stream_epoch"] != stream["stream_epoch"] ->
        Schema.error("stale_epoch")

      Map.get(state.sequences, key, -1) >= String.to_integer(frame["sequence"]) ->
        Schema.error("original_retired")

      true ->
        :ok
    end
  end

  defp credit(state, stream, frame, direction) do
    limits = state.options.limits
    size = byte_size(frame["payload"])
    accepted = size + String.to_integer(stream["accepted_bytes"])

    cond do
      accepted > @max ->
        Schema.error("capacity")

      direction == :receive and map_size(state.pending) >= limits["max_pending_events"] ->
        Schema.error("capacity")

      size + stream["queued_bytes"] > limits["max_stream_queue_bytes"] ->
        Schema.error("capacity")

      size + state.bytes > limits["max_total_queue_bytes"] ->
        Schema.error("capacity")

      true ->
        {:ok, stream}
    end
  end

  @doc false
  @spec accept(map(), map(), map(), :receive | :send) :: map()
  def accept(state, stream, frame, direction) do
    key = {direction, frame["stream_id"]}
    sequence = String.to_integer(frame["sequence"])
    previous = state.sequences[key]
    size = byte_size(frame["payload"])
    gap = if is_nil(previous), do: 0, else: sequence - previous - 1

    continuity =
      cond do
        gap > 0 or "discontinuity" in frame["flags"] -> "gap"
        is_nil(previous) -> "baseline"
        true -> "continuous"
      end

    updated =
      Map.merge(stream, %{
        "last_sequence" => frame["sequence"],
        "continuity" => continuity,
        "lost_frames" => add(stream["lost_frames"], gap),
        "accepted_bytes" => add(stream["accepted_bytes"], size),
        "delivery" => if(direction == :send, do: "local_acceptance", else: "reported")
      })

    state = %{state | sequences: Map.put(state.sequences, key, sequence)}

    if direction == :receive do
      token = make_ref()
      send(state.options.receiver, {:wotex_frame, self(), token, frame})
      pending = Map.put(state.pending, token, {frame["stream_id"], size})

      put_stream(
        %{state | pending: pending, bytes: state.bytes + size},
        Map.update!(updated, "queued_bytes", &(&1 + size))
      )
    else
      put_stream(state, updated)
    end
  end

  @doc false
  @spec release(map(), reference()) :: {:ok, map()} | {:error, map()}
  def release(state, token) do
    case Map.pop(state.pending, token) do
      {nil, _} ->
        Schema.error("stale_epoch")

      {{id, size}, pending} ->
        stream = Enum.find(state.status["streams"], &(&1["stream_id"] == id))
        state = %{state | pending: pending, bytes: state.bytes - size}
        {:ok, put_stream(state, Map.update!(stream, "queued_bytes", &(&1 - size)))}
    end
  end

  @doc false
  @spec retired(map(), map(), :receive | :send) :: map()
  def retired(state, frame, direction) do
    key = {direction, frame["stream_id"]}

    if state.sequences[key] == String.to_integer(frame["sequence"]),
      do: duplicate(state, frame),
      else: state
  end

  @doc false
  @spec duplicate(map(), map()) :: map()
  def duplicate(state, frame) do
    stream = Enum.find(state.status["streams"], &(&1["stream_id"] == frame["stream_id"]))
    put_stream(state, Map.update!(stream, "duplicate_frames", &add(&1, 1)))
  end

  defp add(counter, count), do: Integer.to_string(min(@max, String.to_integer(counter) + count))

  defp put_stream(state, updated) do
    update_in(state, [:status, "streams"], fn streams ->
      Enum.map(streams, fn s -> if s["stream_id"] == updated["stream_id"], do: updated, else: s end)
    end)
  end
end
