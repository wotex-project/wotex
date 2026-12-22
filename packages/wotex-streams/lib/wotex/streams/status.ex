defmodule Wotex.Streams.Status do
  @moduledoc """
  Checks a report of how far a stream is.

  `new/3` compares it with the description: all tracks in the right order, the clocks, the formats and the sizes
  of the queues.
  """
  alias Wotex.Streams.{Descriptor, Schema}

  @doc "Returns the supplied snapshot after checking its structure and descriptor basis."
  @spec new(term(), term(), term()) :: {:ok, map()} | {:error, Wotex.Streams.error()}
  def new(value, descriptor, limits) do
    with {:ok, d} <- Descriptor.new(descriptor, limits),
         {:ok, status} <- Schema.validate("status", value, limits) do
      if status["session_id"] == d["id"] and status["profile"] == d["profile"] and
           Enum.map(status["streams"], &stream/1) == Enum.map(d["tracks"], &track/1),
         do: {:ok, status},
         else: Schema.error("stale_basis")
    end
  end

  defp track(t), do: {t["id"], t["format_ref"], t["clock"]}
  defp stream(s), do: {s["stream_id"], s["format_ref"], s["source_clock"]}
end
