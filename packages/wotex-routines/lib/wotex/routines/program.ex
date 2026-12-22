defmodule Wotex.Routines.Program do
  @moduledoc """
  A compiled routine, with its source.

  You get it from `Wotex.Routines.Compiler`. When you load it again, it is compiled again and compared, so a changed program is
  noticed. Having a program is not permission to run it.
  """

  @enforce_keys [:data]
  defstruct [:data]
  @type t :: %__MODULE__{data: map()}
end
