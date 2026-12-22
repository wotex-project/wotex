defmodule Wotex.Directory.Clock do
  @moduledoc """
  Tells the directory what time it is.

  The time is used for registering, for expiry and for removing expired entries. Use
  `Wotex.Directory.Clock.System` for the clock of the computer, or a fixed clock in your tests.

  Your `c:now/1` gets your own state and returns `{:ok, datetime}` in UTC, or an error. If your time source
  does not work, return the error; do not quietly use another clock.
  """

  @doc "Returns the consumer-owned current instant used by directory decisions."
  @callback now(state :: term()) :: {:ok, DateTime.t()} | {:error, term()}
end
