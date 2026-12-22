defmodule Wotex.Thread.JoinerAdmission do
  @moduledoc """
  Lets one device join the network for a limited time.

  | Field | Meaning |
  | --- | --- |
  | `identity` | Which device; see `Wotex.Thread.JoinerIdentity` |
  | `pskd` | The code of the device, often printed on it: 6 to 32 capital letters and digits, without I, O, Q and Z |
  | `lifetime` | How long, from 1 to 3,600 seconds. Default 60 |

  Start a commissioner first and then give this to `Wotex.Thread.add_joiner/3`. The time starts then.
  Inspecting the value does not show the code, but the value does contain it.

  ## Examples

      iex> {:ok, admission} = Wotex.Thread.JoinerAdmission.new(%{
      ...>   identity: %{eui64: <<42::64>>}, pskd: "WTEST123"
      ...> })
      iex> admission.lifetime
      60
  """

  alias Wotex.Thread.{Error, JoinerIdentity}
  alias Wotex.Thread.OpenThread.CommissioningValue

  @derive {Inspect, only: [:identity, :lifetime]}
  @enforce_keys [:identity, :pskd, :lifetime]
  defstruct [:identity, :pskd, :lifetime]

  @type t :: %__MODULE__{identity: JoinerIdentity.t(), pskd: String.t(), lifetime: 1..3600}

  @doc """
  Checks the device, its password (PSKd) and how long it may join. The default is 60 seconds.
  """
  @spec new(term()) :: {:ok, t()} | {:error, Error.t()}
  def new(%{identity: identity, pskd: pskd} = input) when map_size(input) == 2,
    do: new(%{identity: identity, pskd: pskd, lifetime: 60})

  def new(%{identity: identity, pskd: pskd, lifetime: lifetime} = input)
      when map_size(input) == 3 and is_integer(lifetime) and lifetime in 1..3600 do
    with {:ok, identity} <- normalized_identity(identity), true <- CommissioningValue.pskd?(pskd) do
      {:ok, %__MODULE__{identity: identity, pskd: pskd, lifetime: lifetime}}
    else
      _ -> {:error, Error.new(:invalid_joiner_admission)}
    end
  end

  def new(_), do: {:error, Error.new(:invalid_joiner_admission)}

  @doc false
  @spec parameters(term()) :: {:ok, map()} | {:error, Error.t()}
  def parameters(%__MODULE__{} = admission), do: encode(admission)

  def parameters(input) do
    with {:ok, admission} <- new(input), do: encode(admission)
  end

  defp normalized_identity(%JoinerIdentity{} = identity) do
    with {:ok, _} <- JoinerIdentity.encode(identity), do: {:ok, identity}
  end

  defp normalized_identity(input), do: JoinerIdentity.new(input)

  @doc false
  @spec encode(term()) :: {:ok, map()} | {:error, Error.t()}
  def encode(%__MODULE__{} = admission) when map_size(admission) == 4 do
    with {:ok, valid} <- new(Map.from_struct(admission)),
         {:ok, identity} <- JoinerIdentity.encode(valid.identity),
         do: {:ok, %{identity: identity, pskd: valid.pskd, lifetime: valid.lifetime}}
  end

  def encode(_), do: {:error, Error.new(:invalid_joiner_admission)}
end
