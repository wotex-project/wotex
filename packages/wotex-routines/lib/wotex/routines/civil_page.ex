defmodule Wotex.Routines.CivilPage do
  @moduledoc """
  The due times that `Wotex.Routines.Civil.page/3` found.

  It keeps the request, the time and the results in `:occurrences`. The list is complete for
  the dates in the request. An empty list says nothing about later dates.

  Do not change a page or build one yourself. `Wotex.Routines.Civil.to_map/2` and
  `Wotex.Routines.Civil.event/6` calculate it again and refuse it if anything differs.

  To use the results later, save the request and calculate again. The map from `to_map/2`
  contains only the due times. Before you start a run, check that its due time was not used
  already.
  """

  alias Wotex.Routines.CivilRequest

  @enforce_keys [:request, :time, :occurrences]
  defstruct [:request, :time, :occurrences]

  @type t :: %__MODULE__{request: CivilRequest.t(), time: map(), occurrences: [map()]}
end
