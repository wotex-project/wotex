defmodule Wotex.Directory.Clock.System do
  @moduledoc """
  Uses the UTC clock of the computer.

  Entries expire at the right moment only if that clock is right. If you need a guaranteed time, or a fixed
  time in tests, write your own `Wotex.Directory.Clock`.
  """

  @behaviour Wotex.Directory.Clock

  @impl Wotex.Directory.Clock
  def now(_), do: {:ok, DateTime.utc_now()}
end
