defmodule Wotex.Zigbee.Continuity.Profile do
  @moduledoc """
  Public, inert identity for the offline CC26x2 continuity profile.

  Pin the exact hardware model and revision in `:chip_revision`, the installed
  image and the consumer's security policy using raw 32-byte SHA-256 digests.
  The policy must require install codes, unique peer link keys and no insecure
  fallback. Include the active network-key sequence, never the key or a counter.

  The profile describes a commissioned coordinator. It does not grant custody,
  qualify any particular firmware or identify an atomic snapshot. A replacement
  may have a different serial device identity. Firmware, chip revision and
  security policy must still match.
  """

  alias Wotex.Zigbee.{Error, Firmware}
  alias Wotex.Zigbee.Network.{Identity, Snapshot}

  @enforce_keys ~w(family chip_revision device_id version firmware_sha256 policy_sha256
                   coordinator_ieee extended_pan_id pan_id channel network_key_sequence)a
  defstruct @enforce_keys

  @type t :: %__MODULE__{
          family: :ti_cc26x2,
          chip_revision: binary(),
          device_id: binary(),
          version: Firmware.version(),
          firmware_sha256: Firmware.digest(),
          policy_sha256: Firmware.digest(),
          coordinator_ieee: <<_::64>>,
          extended_pan_id: <<_::64>>,
          pan_id: 0..65_534,
          channel: 11..26,
          network_key_sequence: byte()
        }

  @doc "Builds an exact expected identity without opening, quiescing or changing a coordinator."
  @spec new(keyword()) :: {:ok, t()} | {:error, Error.t()}
  def new(options) do
    with true <- Keyword.keyword?(options),
         true <- length(options) == length(@enforce_keys),
         true <- Enum.sort(Keyword.keys(options)) == Enum.sort(@enforce_keys),
         profile = struct(__MODULE__, options),
         true <- valid?(profile) do
      {:ok, profile}
    else
      _ -> {:error, %Error{kind: :invalid_value, operation: :continuity}}
    end
  end

  @doc "Checks every field after copying, including the exact CC26x2 backend family."
  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{} = profile) when map_size(profile) == length(@enforce_keys) + 1 do
    Enum.all?(@enforce_keys, &Map.has_key?(profile, &1)) and
      valid_build?(profile) and valid_network?(profile)
  end

  def valid?(_), do: false

  @doc """
  Compares the observable fields to a pinned live identity and metadata from
  that same epoch. The consumer must independently verify chip revision,
  policy, key sequence and private state under isolation before committing.
  """
  @spec matches?(t(), Firmware.identity(), Snapshot.t()) :: boolean()
  def matches?(
        profile,
        %{device_id: id, version: version, sha256: digest, owner_epoch: epoch} = identity,
        %Snapshot{owner_epoch: epoch} = snapshot
      )
      when map_size(identity) == 4 do
    valid?(profile) and profile.device_id === id and profile.version === version and
      profile.firmware_sha256 === digest and Identity.matches_snapshot?(profile, snapshot)
  end

  def matches?(_, _, _), do: false

  defp valid_build?(profile) do
    profile.family == :ti_cc26x2 and is_binary(profile.chip_revision) and
      byte_size(profile.chip_revision) in 1..64 and is_binary(profile.device_id) and
      byte_size(profile.device_id) in 1..128 and match?(<<_::256>>, profile.firmware_sha256) and
      match?(<<_::256>>, profile.policy_sha256) and is_tuple(profile.version) and
      tuple_size(profile.version) == 5 and
      Enum.all?(Tuple.to_list(profile.version), &(&1 in 0..255))
  end

  defp valid_network?(profile) do
    profile.network_key_sequence in 0..255 and Identity.valid?(profile)
  end
end
