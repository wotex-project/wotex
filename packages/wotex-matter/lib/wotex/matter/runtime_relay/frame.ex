defmodule Wotex.Matter.RuntimeRelay.Frame do
  @moduledoc """
  One value from a `Wotex.Matter.RuntimeRelay`.

  It can be read only once, by the process that it was sent to. Inspecting it does not show the value.
  """

  alias Wotex.Matter.Error

  @derive {Inspect, only: [:generation]}
  @enforce_keys [:pid, :generation, :token, :value]
  defstruct [:pid, :generation, :token, :value]

  @opaque t :: %__MODULE__{
            pid: pid(),
            generation: binary(),
            token: reference(),
            value: {:value, term(), map()} | {:error, Error.t()}
          }
end
