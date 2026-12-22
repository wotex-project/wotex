defmodule Wotex.Zigbee.Firmware do
  @moduledoc """
  Checks which firmware is installed before the connection opens.

  A version number is easy to copy. If you must be sure, let a process of your application
  check the firmware itself.

  1. Create a pin with `new/2`: the pid of your process and the SHA-256 of the image that you
     approved, as 32 bytes. Use it as `:firmware` in `Wotex.Zigbee.Config.new/1`.
  2. For every new connection, your process gets `{:zigbee_firmware, challenge}`.
  3. Measure the firmware and call `reply/2` once, before `:deadline_ms` (local monotonic
     time). Give the real hardware ID, version and digest, or `:unavailable`.

  The approved digest is not in the challenge, so that your process cannot return it by
  accident. Measure what is on the device. A file on your computer does not say what is
  installed.

  Do not let the process that calls `Wotex.Zigbee.open/1` do the check; it is waiting and
  cannot answer.

  Without a correct answer in time, the connection does not open. It never continues with only
  the version number. Do not put keys, firmware or error details in the reply.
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
