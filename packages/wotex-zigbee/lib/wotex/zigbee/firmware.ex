defmodule Wotex.Zigbee.Firmware do
  @moduledoc """
  Consumer pin and measurement port for one ZNP firmware artifact.

  Supply `new/2` with a local verifier process and the 32 raw SHA-256 bytes of
  the approved image. Pass the pin as `:firmware` to `Wotex.Zigbee.Config.new/1`.
  Construction starts nothing. After an exact version reply, each new owner
  sends the verifier `{:zigbee_firmware, challenge}`. Keep the verifier
  independent of the process waiting for `Wotex.Zigbee.open/1`.

  Verify the exact installed bytes and hardware through a trusted consumer
  procedure. Reply once with `reply/2`, using the actual hardware identifier,
  version and digest or `:unavailable`. The challenge contains no approved
  digest. A version tuple, a file in a deployment directory or an echoed
  challenge alone cannot identify the installed image. Never send firmware,
  credential bytes or verifier diagnostics.

  The one-use reply address is scoped to the current negotiation. Respond by
  `:deadline_ms` in local monotonic milliseconds. An independent ready wait
  may end admission earlier. A reset, loss, denial, mismatch or expired
  deadline cannot fall back to version-only startup. The consumer owns the
  verifier lifetime and trust in its measurement process.
  """

  alias Wotex.Zigbee.Error

  @derive {Inspect, only: [:verifier]}
  @enforce_keys [:verifier, :sha256]
  defstruct @enforce_keys

  @type digest :: <<_::256>>
  @type version :: {byte(), byte(), byte(), byte(), byte()}
  @type t :: %__MODULE__{verifier: pid(), sha256: digest()}
  @type challenge :: %{
          device_id: binary(),
          version: version(),
          owner_epoch: reference(),
          reply_to: reference(),
          deadline_ms: integer()
        }
  @type observation :: %{device_id: binary(), version: version(), sha256: digest()}
  @type identity :: %{
          device_id: binary(),
          version: version(),
          owner_epoch: reference(),
          sha256: digest() | nil
        }

  @doc "Pins an exact image digest without contacting the verifier."
  @spec new(pid(), digest()) :: {:ok, t()} | {:error, Error.t()}
  def new(verifier, <<_::256>> = digest) when is_pid(verifier),
    do: {:ok, %__MODULE__{verifier: verifier, sha256: :binary.copy(digest)}}

  def new(_, _), do: {:error, %Error{kind: :invalid_config, operation: :firmware}}

  @doc "Checks the exact pin shape without measuring firmware or testing liveness."
  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{verifier: pid, sha256: <<_::256>>} = pin),
    do: is_pid(pid) and map_size(pin) == 3

  def valid?(_), do: false

  @doc """
  Submits a measurement or refuses verification. A successful send cannot
  confirm acceptance. Late or duplicate replies to a spent address are dropped.
  """
  @spec reply(challenge(), {:ok, observation()} | :unavailable) :: :ok | {:error, Error.t()}
  def reply(%{reply_to: address, owner_epoch: epoch}, result)
      when is_reference(address) and is_reference(epoch) and node(address) == node() do
    send(address, {:zigbee_firmware_reply, address, epoch, measurement(result)})
    :ok
  end

  def reply(_, _), do: {:error, %Error{kind: :invalid_value, operation: :firmware}}

  defp measurement({:ok, %{device_id: id, version: version, sha256: <<_::256>>} = value})
       when map_size(value) == 3 and is_binary(id) and byte_size(id) in 1..128 and
              is_tuple(version) and tuple_size(version) == 5 do
    if Enum.all?(Tuple.to_list(version), &(is_integer(&1) and &1 in 0..255)),
      do: value,
      else: :mismatch
  end

  defp measurement(:unavailable), do: :unavailable
  defp measurement(_), do: :mismatch
end
