defmodule Wotex.BACnet.COVCache do
  @moduledoc """
  Remembers recent reports, so that you do not get one twice.

  A device repeats a report if it did not receive the confirmation. The last 1,024 reports are kept for a limited
  time. A repeat does not make that time longer.

  ## Examples

      iex> {false, cache} = Wotex.BACnet.COVCache.touch([], :report, 100, 50)
      iex> {true, ^cache} = Wotex.BACnet.COVCache.touch(cache, :report, 120, 50)
      iex> Wotex.BACnet.COVCache.touch(cache, :report, 150, 50)
      {false, [{:report, 200}]}
  """

  @doc false
  @spec touch([{term(), integer()}], term(), integer(), 1..60_000) ::
          {boolean(), [{term(), integer()}]}
  def touch(entries, key, now, window) do
    live = Enum.reject(entries, fn {_, expires} -> expires <= now end)

    if List.keymember?(live, key, 0) do
      {true, live}
    else
      retained = if length(live) == 1024, do: tl(live), else: live
      {false, Enum.concat(retained, [{key, now + window}])}
    end
  end
end
