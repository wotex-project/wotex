defmodule Wotex.Streams.Frame do
  @moduledoc """
  One piece of data in a stream, with its track and time.

  `new/3` checks it against the description of the stream and the limits. The contents are not read. A session
  can still refuse a good frame, for example if the receiver is too slow.
  """
  alias Wotex.Streams.{Descriptor, Schema}

  @doc "Checks both payload ceilings and the source clock required by any ticks."
  @spec new(term(), term(), term()) :: {:ok, map()} | {:error, Wotex.Streams.error()}
  def new(value, descriptor, limits) do
    with {:ok, descriptor} <- Descriptor.new(descriptor, limits),
         {:ok, frame} <- Schema.validate("frame", value, limits) do
      track = Enum.find(descriptor["tracks"], &(&1["id"] == frame["stream_id"]))

      cond do
        is_nil(track) -> Schema.error("unsupported_format")
        byte_size(frame["payload"]) > track["maximum_frame_bytes"] -> Schema.error("capacity")
        is_nil(track["clock"]) and not is_nil(frame["source_ticks"]) -> Schema.error("clock_lost")
        true -> {:ok, frame}
      end
    end
  end
end
