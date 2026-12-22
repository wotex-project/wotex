defmodule Wotex.Zigbee.Continuity.Store do
  @moduledoc """
  Makes backups of a coordinator, restores them and helps after a loss.

  Implement this behaviour only if you have a tested way to read and write the complete state
  of a coordinator while it is offline. The normal serial connection of this package cannot
  do that. A mistake here can make two coordinators use the same counters, and that breaks
  the security of the network.

  ## Rules for your implementation

  - **Keep both devices offline.** Never start a radio or open the network in a callback. Also
    after an error, a timeout or a crash, both stay offline until someone starts one on
    purpose.
  - **Lock in your storage.** Only one attempt at a time. The lock must also work if the
    process stops or the deadline passes.
  - **Check the deadline yourself.** This package cannot interrupt a callback.
  - **Never repeat or undo a commit.** If you do not know whether it worked, keep both devices
    out of use.
  - **Keep secrets.** Do not return, log or raise keys, counters or the backup itself. Callback
    inputs, results and error texts must not be logged either.

  ## Compare without showing keys

  To compare the state before and after, you return a reference for each key. Within one
  attempt, the same key always has the same reference and different keys have different ones.
  Make new references for every attempt.

  Include the counter for sending on the network, the last counter received from each device,
  and both counters of the link key of each device. Refuse if one is missing, if there are
  other keys or counters, or if a key change is not finished.

  Call these functions from a separate process of your application. You also handle signed
  backups, permission, recovery after a crash and proof of which firmware is installed.
  """

  alias Wotex.Zigbee.Continuity.{Backup, Profile}
  alias Wotex.Zigbee.Error

  @derive {Inspect, only: [:adapter]}
  @enforce_keys [:adapter, :handle]
  defstruct @enforce_keys

  @type handle :: pid() | reference()
  @type t :: %__MODULE__{adapter: module(), handle: handle()}
  @type operation :: :backup | :restore | :rekey_and_reenroll
  @type intent :: %{
          operation: operation(),
          attempt: reference(),
          source: Profile.t(),
          target: Profile.t(),
          backup: Backup.t() | nil,
          deadline_ms: integer()
        }

  @typedoc "Private comparison data valid only in the calling custody process for one attempt."
  @type ledger :: %{
          network: reference(),
          network_out: 0..0xFFFFFFFF,
          peers: %{
            optional(<<_::64>>) => %{
              link: reference(),
              network_in: 0..0xFFFFFFFF,
              link_in: 0..0xFFFFFFFF,
              link_out: 0..0xFFFFFFFF
            }
          }
        }
  @type prepared :: %{
          attempt: reference(),
          source: Profile.t(),
          target: Profile.t(),
          isolation: :exclusive,
          joining: :closed,
          security: :install_code_only,
          procedure: :qualified_atomic,
          generation: non_neg_integer(),
          backup: Backup.t() | nil,
          watermark: ledger(),
          snapshot: ledger() | nil,
          staged: ledger()
        }
  @type readback :: %{
          attempt: reference(),
          target: Profile.t(),
          isolation: :exclusive,
          joining: :closed,
          security: :install_code_only,
          generation: pos_integer(),
          backup: Backup.t() | nil,
          status: :published | :consumed | :retired,
          resident: ledger(),
          watermark: ledger()
        }

  @doc """
  Authorize this exact operation with a fresh, operation-specific permission.
  Bind the attempt to the caller, isolate the source and offline target, and
  exclude other owners. Return the same attempt and a finite expiry in local
  monotonic milliseconds. No mutation of coordinator state is permitted.
  """
  @callback reserve(handle(), reference(), intent()) ::
              {:ok, reference(), integer()} | :denied | :busy | {:error, term()}

  @doc """
  Observe the actual device profiles, security and independent durable
  generation and high-water records while fenced. For backup, stage a
  coherent, privately sealed image with the next generation. For restore,
  authenticate the exact locator and stage a qualified counter advance.
  For recovery, stage a fresh network key and an empty peer table, without
  any image. Do not publish, import or activate during preparation.
  """
  @callback prepare(handle(), intent()) :: {:ok, prepared()} | {:error, term()}

  @doc """
  Commit only the unchanged private stage under a current caller-bound
  reservation. Atomically recheck authorization, isolation, expiry, generation,
  seal and all high-water records, advance the durable generation once and
  consume the attempt. A restore consumes its backup. Recovery retires the
  previous network and its images. Leave both coordinators offline.
  """
  @callback commit(handle(), intent()) :: :ok | {:error, term()}

  @doc """
  Independently reread the committed state, including durable watermarks.
  For backup, the resident inventory is the quiesced source. For restore
  and recovery it is the offline target. Do not return cached stage values.
  """
  @callback read_back(handle(), intent()) :: {:ok, readback()} | {:error, term()}

  @doc """
  Discard an uncommitted stage and release only this attempt's reservation.
  Called once even on a failed or ambiguous reservation. Ignore an unknown
  attempt. Return promptly even after expiry. Retain physical isolation.
  """
  @callback release(handle(), reference()) :: :ok | {:error, term()}

  @doc "Builds an inert port using an opaque consumer handle, without loading the adapter."
  @spec new(module(), handle()) :: {:ok, t()} | {:error, Error.t()}
  def new(adapter, handle) do
    store = %__MODULE__{adapter: adapter, handle: handle}

    if valid?(store),
      do: {:ok, store},
      else: {:error, %Error{kind: :invalid_config, operation: :continuity}}
  end

  @doc "Checks the exact shape of the consumer port without invoking it."
  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{adapter: module, handle: handle} = store) do
    map_size(store) == 3 and is_atom(module) and module not in [nil, true, false] and
      (is_pid(handle) or is_reference(handle))
  end

  def valid?(_), do: false
end
