defmodule Wotex.Streams.Result do
  @moduledoc """
  The answer to a control message.

  `new/4` checks that it belongs to that message and session, so that an old answer is not taken for a new
  one.
  """

  alias Wotex.Streams.{Control, Descriptor, Schema, Status}

  @doc "Rejects changed correlation fields and substituted status snapshots."
  @spec new(term(), term(), term(), term()) :: {:ok, map()} | {:error, Wotex.Streams.error()}
  def new(value, original, descriptor, limits) do
    with {:ok, d} <- Descriptor.new(descriptor, limits),
         {:ok, request} <- Control.new(original, limits),
         {:ok, result} <- Schema.validate("result", value, limits) do
      if matches?(result, request, d) and snapshot?(result, d, limits),
        do: {:ok, result},
        else: Schema.error("protocol_error")
    end
  end

  defp matches?(result, original, d) do
    result["request_id"] == original["request_id"] and
      result["request_sequence"] == original["request_sequence"] and
      result["session_id"] == d["id"] and
      result["session_epoch"] == original["expected_session_epoch"]
  end

  defp snapshot?(%{"status" => nil, "disposition" => disposition}, _, _),
    do: disposition == "refused"

  defp snapshot?(result, d, limits) do
    status = result["status"]

    status["session_epoch"] == result["session_epoch"] and
      match?({:ok, _}, Status.new(status, d, limits))
  end
end
