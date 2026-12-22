defmodule Wotex.Routines.CalendarPage do
  @moduledoc """
  The due times that `Wotex.Routines.Calendar` found, and where to continue.

  Do not change a page or build one yourself. `Wotex.Routines.Calendar` calculates it again
  before it uses one.
  """

  alias Wotex.Routines.{CalendarCursor, CalendarRequest}
  @enforce_keys [:request, :time, :occurrences, :next_cursor]
  defstruct [:request, :time, :occurrences, :next_cursor]

  @type t :: %__MODULE__{
          request: CalendarRequest.t(),
          time: map(),
          occurrences: [map()],
          next_cursor: CalendarCursor.t() | nil
        }
end
