defmodule Wotex.Routines.DriverHandle do
  @moduledoc """
  Refers to one running `Wotex.Routines.Driver`.

  Do not store it: it does not work after a restart. Having it is not a permission.
  """

  @enforce_keys [:pid, :token, :counter, :capacity]
  defstruct [:pid, :token, :counter, :capacity]

  @type t :: %__MODULE__{
          pid: pid(),
          token: reference(),
          counter: :ets.tid(),
          capacity: pos_integer()
        }
end
