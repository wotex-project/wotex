defmodule Wotex.CoAP.Observe do
  @moduledoc """
  Decides whether a value is newer than the last one (RFC 7641).

  UDP can deliver messages in the wrong order. Each has a number of 24 bits that starts again after the highest one. `fresh?/3`
  gets the last number, the new number and the milliseconds in between. A wrong number gives `false`.

  ## Examples

      iex> Wotex.CoAP.Observe.fresh?(10, 11, 100)
      true

      iex> Wotex.CoAP.Observe.fresh?(11, 10, 100)
      false
  """

  import Bitwise

  @doc "Tests 24-bit serial freshness, including wraparound and the 128-second escape."
  @spec fresh?(non_neg_integer(), non_neg_integer(), non_neg_integer()) :: boolean()
  def fresh?(previous, current, elapsed_ms)
      when previous in 0..16_777_215 and current in 0..16_777_215 and is_integer(elapsed_ms) and
             elapsed_ms >= 0,
      do:
        elapsed_ms > 128_000 or
          (current != previous and band(current - previous, 0xFFFFFF) < 0x800000)

  def fresh?(_, _, _), do: false
end
