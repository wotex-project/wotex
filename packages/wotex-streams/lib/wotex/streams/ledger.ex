defmodule Wotex.Streams.Ledger do
  @moduledoc false

  alias Wotex.Streams.Schema

  @doc false
  @spec lookup(map(), map()) :: :new | {:retained, term()} | {:error, map()}
  def lookup(state, original) do
    sequence = String.to_integer(original["request_sequence"])
    id = original["request_id"]

    cond do
      original["expected_session_epoch"] != state.status["session_epoch"] ->
        Schema.error("stale_epoch")

      state.watermark == 0 and sequence != 1 ->
        Schema.error("invalid_input")

      Map.has_key?(state.records, sequence) ->
        case state.records[sequence] do
          {^original, outcome} -> {:retained, outcome}
          _ -> Schema.error("request_conflict")
        end

      sequence <= state.watermark ->
        Schema.error("original_retired")

      Enum.any?(state.records, fn {_, {prior, _}} -> prior["request_id"] == id end) ->
        Schema.error("request_conflict")

      true ->
        :new
    end
  end

  @doc false
  @spec record(map(), map(), term()) :: map()
  def record(state, original, outcome) do
    sequence = String.to_integer(original["request_sequence"])
    records = Map.put(state.records, sequence, {original, outcome})
    max = state.options.limits["max_retained_originals"]

    records =
      if map_size(records) > max,
        do: Map.delete(records, Enum.min(Map.keys(records))),
        else: records

    %{state | records: records, watermark: sequence}
  end

  @doc false
  @spec result(map(), map(), String.t(), map() | nil) :: map()
  def result(status, original, disposition, error) do
    %{
      "session_id" => status["session_id"],
      "session_epoch" => status["session_epoch"],
      "request_id" => original["request_id"],
      "request_sequence" => original["request_sequence"],
      "status" => status,
      "disposition" => disposition,
      "error" => error
    }
  end
end
