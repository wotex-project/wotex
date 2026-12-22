defmodule Wotex.Thread.OpenThread do
  @moduledoc """
  Runs a Thread node on Linux, and lets you manage its network.

  Build the program first with `mix wotex.thread.native.build`. You also need a Thread radio.

  | Option | Meaning |
  | --- | --- |
  | `executable` | The absolute path of the program |
  | `executable_sha256` | Its SHA-256 in lowercase. Another program is not started |
  | `radio_url` | The radio: `spinel+hdlc+uart:///…`, `spinel+hdlc+forkpty:///…` or `spinel+spi:///…` |
  | `interface` | The name of the network interface, at most 15 characters |
  | `storage_path` | Where the network settings are saved |
  | `storage_mode` | `:create_new` or `:open_existing` |
  | `owner` | The process that the session belongs to |
  | `timeout` | From 1 to 60,000 ms. Default 5,000 |
  | `allow_network_creation` | Needed to create a network. Default false |

  All but the last two are required. `connect/1` waits until the node is ready. To use a supervisor, add
  `child_spec/1` and get the session with `session/1`. It is not restarted automatically.

  When the session closes or its owner ends, the node and its interface stop. The saved settings stay.

  If joining succeeds, the device has the settings of the network. It may still need time to connect; follow
  the state with `Wotex.Thread.subscribe/2`.
  """

  @behaviour Wotex.Thread.Client
  alias Wotex.Thread.{Error, Session}
  alias Wotex.Thread.OpenThread.Connection

  @opaque handle :: %Connection{pid: pid(), reference: reference(), generation: 1}

  @doc "Acquires the explicitly configured native SDK and returns its opaque handle."
  @impl Wotex.Thread.Client
  @spec connect(term()) :: {:ok, handle()} | {:error, Error.t()}
  def connect(options) do
    with {:ok, pid} <- Connection.start(options, :unlinked),
         {:ok, session} <- Connection.session(pid),
         do: {:ok, session.handle}
  end

  @doc "Starts a linked session owner; call session/1 to await SDK acquisition."
  @spec start_link(term()) :: {:ok, pid()} | {:error, Error.t()}
  def start_link(options), do: Connection.start(options, :link)

  @doc "Returns a temporary worker specification; failed generations never restart automatically."
  @spec child_spec(term()) :: Supervisor.child_spec()
  def child_spec(options),
    do: %{
      id: __MODULE__,
      start: {__MODULE__, :start_link, [options]},
      restart: :temporary,
      type: :worker,
      shutdown: 1000
    }

  @doc "Returns the acquired Session from its explicitly supervised owner process."
  @spec session(term()) :: {:ok, Session.t()} | {:error, Error.t()}
  defdelegate session(pid), to: Connection

  @doc "Executes one validated native request under a single finite deadline."
  @impl Wotex.Thread.Client
  @spec request(term(), term(), term()) :: {:ok, term()} | {:error, Error.t()}
  defdelegate request(handle, message, timeout), to: Connection

  @doc "Registers a native State subscription for `receiver` with a bounded delivery queue."
  @spec subscribe(term(), pid(), 1..10_000, 1..60_000) ::
          {:ok, Wotex.Thread.Subscription.t()} | {:error, Error.t()}
  defdelegate subscribe(handle, receiver, queue_limit, timeout), to: Connection

  @doc "Cancels a native State subscription and waits for its retirement barrier."
  @spec unsubscribe(term(), term(), 1..60_000) :: :ok | {:error, Error.t()}
  defdelegate unsubscribe(handle, subscription, timeout), to: Connection

  @doc "Closes an owned generation and waits for bounded native resource cleanup."
  @impl Wotex.Thread.Client
  @spec disconnect(term()) :: :ok | {:error, Error.t()}
  defdelegate disconnect(handle), to: Connection
end
