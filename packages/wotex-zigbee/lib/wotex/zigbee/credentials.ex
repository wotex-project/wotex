defmodule Wotex.Zigbee.Credentials do
  @moduledoc """
  Asks your application for permission before the network is changed.

  Opening the network for new devices, moving it to another channel and changing its key can
  all break it. Before each of these, the coordinator process calls your implementation of
  this behaviour. You decide; the network key stays with you.

  `new/2` takes your module and a handle: a pid or reference that lets your module find its
  data. Never use a key, counter or file path as the handle. Creating the port starts nothing.

  ## `authorize/3`

  You get the request, a new `Wotex.Zigbee.Network.Snapshot`, the owner epoch, the current
  monotonic time and the deadline. Return `{:ok, expires_at_ms}` with the time until which
  the permission is valid, or `{:error, reason}`. The reason stays private; callers see a
  general error.

  Always check that the network is the one you expect and that nobody else is changing it.
  Then check what the operation needs:

  | Operation | Refuse if |
  | --- | --- |
  | Permit join | Your Trust Center rules or install-code support do not allow it |
  | Channel migration | The firmware cannot do it, the update ID cannot go one higher (it does not wrap), or the delay is too short for a broadcast to reach everyone |
  | Key rotation | The firmware's key commands, the active key sequence, the counters, the way the key is sent out or one of the delays has not been verified |

  Key rotation asks twice: first for `:update`, then for `:switch`. The second request also
  contains the answer to the first. The snapshot does not contain the key sequence, so you
  must know it yourself.

  ## `with_network_key/4`

  Only needed for key rotation; without it, rotation is refused. It is called after
  `:update` was permitted.

  1. Get a new key that was never used: 16 bytes, not all `0x00` and not all `0xFF`.
  2. Call the writer that you received, once, in the same process.
  3. Return `:ok` only if the writer returned `:ok`.

  The writer stops working when your function returns. Do not return the key, log it or
  put it in an exception. The key is in memory for a short time to be written to the serial
  port; this package cannot promise that it is erased.

  ## Time

  The permission must last for the whole operation, not only for sending the command:

  | Operation | Time that must be left when the command is sent |
  | --- | --- |
  | Permit join | The time that the network stays open |
  | Channel migration | The delay before the check; the check itself must also finish in time |
  | Key update | Sending the key out and the delay after it |
  | Key switch | The delay after it |

  Your permission can shorten the deadline but not extend it. Return in time: the
  coordinator process waits for you and cannot interrupt you. If you are late, the command
  is not sent.

  ## After a failure

  An error does not mean that nothing happened. A key update that failed can still have
  replaced the second key in the coordinator, and a failed switch can still happen later.
  Answers from devices do not say which key they use. Check the key sequence, the counters
  and the devices in another way.
  """

  alias Wotex.Zigbee.{ChannelMigration, Error, KeyRotation, PermitJoin, Reply}
  alias Wotex.Zigbee.Network.Snapshot

  @derive {Inspect, only: [:module]}
  @enforce_keys [:module, :handle]
  defstruct @enforce_keys

  @type handle :: pid() | reference()
  @type t :: %__MODULE__{module: module(), handle: handle()}
  @type administration_context :: %{
          operation: :permit_join | :channel_migration,
          owner_epoch: reference(),
          request: PermitJoin.t() | ChannelMigration.t(),
          network: Snapshot.t(),
          now_ms: integer(),
          deadline_ms: integer()
        }

  @type rotation_context :: %{
          operation: :key_rotation,
          phase: :update | :switch,
          owner_epoch: reference(),
          request: KeyRotation.t(),
          network: Snapshot.t(),
          update: Reply.t() | nil,
          now_ms: integer(),
          deadline_ms: integer()
        }
  @type context :: administration_context() | rotation_context()

  @callback authorize(handle(), context(), pos_integer()) ::
              {:ok, integer()} | {:error, term()}

  @typedoc "A one-use, owner-process-only writer for transient private key bytes."
  @type key_writer :: (binary() -> :ok | {:error, Error.kind()})

  @doc "Obtains a private network key and invokes the supplied writer once within its budget."
  @callback with_network_key(handle(), rotation_context(), pos_integer(), key_writer()) ::
              :ok | {:error, term()}
  @optional_callbacks with_network_key: 4

  @doc "Builds an inert custody port using an explicit module and opaque consumer handle."
  @spec new(module(), handle()) :: {:ok, t()} | {:error, Error.t()}
  def new(module, handle) do
    port = %__MODULE__{module: module, handle: handle}

    if valid?(port),
      do: {:ok, port},
      else: {:error, %Error{kind: :invalid_value, operation: :credentials}}
  end

  @doc "Revalidates the exact port shape without loading a module or consulting its custody."
  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{} = port),
    do:
      map_size(port) == 3 and Map.has_key?(port, :module) and Map.has_key?(port, :handle) and
        is_atom(port.module) and port.module != nil and
        (is_pid(port.handle) or is_reference(port.handle))

  def valid?(_), do: false
end
