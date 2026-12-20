defmodule Wotex.Zigbee.Continuity.Backup do
  @moduledoc """
  Public locator for one privately sealed coordinator snapshot.

  The digest identifies the sealed artifact in consumer storage. Keep that
  artifact, its authenticated manifest and durable high-water records in
  custody. This value contains no image bytes or authorization. Reconstructing
  it does not prove authenticity, freshness or exclusivity.
  """

  alias Wotex.Zigbee.Continuity.Profile
  alias Wotex.Zigbee.{Error, Firmware}

  @enforce_keys [:source, :generation, :sealed_sha256]
  defstruct @enforce_keys

  @type t :: %__MODULE__{
          source: Profile.t(),
          generation: 1..0x7FFFFFFFFFFFFFFF,
          sealed_sha256: Firmware.digest()
        }

  @doc "Rebuilds a locator from its public fields for an explicit restore request."
  @spec new(Profile.t(), pos_integer(), Firmware.digest()) :: {:ok, t()} | {:error, Error.t()}
  def new(source, generation, digest) do
    backup = %__MODULE__{source: source, generation: generation, sealed_sha256: digest}

    if valid?(backup),
      do: {:ok, backup},
      else: {:error, %Error{kind: :invalid_value, operation: :continuity}}
  end

  @doc "Checks the exact locator shape and bounds without querying custody."
  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{source: source, generation: n, sealed_sha256: <<_::256>>} = backup)
      when map_size(backup) == 4 and is_integer(n) and n in 1..0x7FFFFFFFFFFFFFFF,
      do: Profile.valid?(source)

  def valid?(_), do: false
end
