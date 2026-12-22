defmodule Wotex.UDP do
  @moduledoc """
  Sends and receives UDP packets with limits on size, time and memory.

      {:ok, local} = Wotex.UDP.Endpoint.bind({127, 0, 0, 1}, 0)
      {:ok, config} = Wotex.UDP.Config.new(local: local)
      {:ok, handle} = Wotex.UDP.open(config)
      {:ok, bound} = Wotex.UDP.local(handle)
      :ok = Wotex.UDP.close(handle)

  Each socket has its own process. `open/1` ties it to the calling process;
  `child_spec/2` puts it under your supervisor, and `handle/1` then returns its handle.

  ## Errors to expect

  | Code | Meaning |
  | --- | --- |
  | `:timeout` | Nothing happened in time |
  | `:overload` | A limit from `Wotex.UDP.Config` was reached; nothing was sent |
  | `:closed` | The socket was closed while the call was waiting |
  | `:owner_lost` | The socket's process has ended |
  | `:stale_handle` | The handle belongs to an earlier socket |

  `close/1` cancels waiting calls. It counts as a call too, so it can return `:overload`.

  A timeout of 0 checks for a packet without waiting for one. It can still take up to
  100 ms to reach the socket's process, or `max_timeout_ms` if that is lower. If other
  calls are waiting, it returns `:timeout`.

  A successful send means that the local system accepted the packet, not that it arrived.
  Nothing is sent again, and packet contents are never read.
  """

  alias Wotex.UDP.{Config, Datagram, Endpoint, Error, Handle, Owner}

  @type result(value) :: {:ok, value} | {:error, Error.t()}

  @doc """
  Starts one socket owner for the lifetime of the calling process.

  The owner closes on normal or abnormal caller exit. Passing the handle
  to another process does not transfer ownership. Use `child_spec/2` for
  a socket that must outlive the opener.
  """
  @spec open(Config.t()) :: result(Handle.t())
  def open(config) do
    if Config.valid?(config) do
      start_owner(config)
    else
      {:error, %Error{kind: :invalid_config, operation: :open, reason: nil}}
    end
  end

  defp start_owner(config) do
    case Owner.start_owned(config) do
      {:ok, owner} ->
        Process.link(owner)
        Owner.handle(owner)

      {:error, %Error{} = error} ->
        {:error, error}

      {:error, reason} ->
        {:error, Error.from_socket(:open, reason)}
    end
  end

  @doc """
  Returns a temporary child specification. The consumer may override `:restart`.

  Recheck interface identity and permissions before replacing a retired owner.
  """
  @spec child_spec(Config.t(), keyword()) :: Supervisor.child_spec()
  def child_spec(%Config{} = config, options \\ []) do
    Supervisor.child_spec({Owner, config}, options)
  end

  @doc "Returns the handle of a socket process on this node."
  @spec handle(pid()) :: result(Handle.t())
  def handle(owner), do: Owner.handle(owner)

  @doc "Closes the socket, leaves its groups and waits until its process has ended."
  @spec close(Handle.t()) :: :ok | {:error, Error.t()}
  def close(handle), do: Owner.call(handle, :close, [])

  @doc "Returns the socket's own address, including a port that the system chose."
  @spec local(Handle.t()) :: result(Endpoint.t())
  def local(handle), do: Owner.call(handle, :local, [])

  @doc """
  Sends one binary datagram before a finite timeout, without retry.

  The owner charges each broadcast or multicast attempt once, even on a
  socket error. A send that would exceed either rolling group limit in
  `Wotex.UDP.Config` returns `:overload` before socket I/O. It never waits
  for the window to clear.

  A multicast route error (`:enodev`, `:enxio`, `:enetdown`, `:enetunreach` or
  `:eaddrnotavail`) retires the owner and cancels other accepted operations.
  The consumer must also close the owner on observed interface changes.
  """
  @spec send(Handle.t(), Endpoint.t(), binary(), non_neg_integer()) :: :ok | {:error, Error.t()}
  def send(handle, destination, data, timeout) do
    Owner.call(handle, :send, [destination, data, timeout])
  end

  @doc """
  Receives one complete bounded datagram and its untrusted source.

  A detected multicast membership mismatch returns `:membership_mismatch`
  without the datagram. The same error discards a partial `recv_batch/3`.
  """
  @spec recv(Handle.t(), non_neg_integer()) :: result(Datagram.t())
  def recv(handle, timeout), do: Owner.call(handle, :recv, [timeout])

  @doc "Receives up to `count` packets. The timeout covers all of them."
  @spec recv_batch(Handle.t(), pos_integer(), non_neg_integer()) :: result([Datagram.t()])
  def recv_batch(handle, count, timeout), do: Owner.call(handle, :recv_batch, [count, timeout])

  @doc """
  Joins a multicast group on a concrete IPv4 address or positive IPv6 interface index.

  Linux wildcard and group binds track up to 256 group and interface pairs.
  An IPv4 membership address must identify exactly one local link. The
  owner checks the incoming interface even for packets queued before leave.
  Further joins return `:overload` until a successful leave frees a slot.
  """
  @spec join(Handle.t(), Endpoint.t(), Endpoint.address() | pos_integer()) ::
          :ok | {:error, Error.t()}
  def join(handle, group, interface), do: Owner.call(handle, :join, [group, interface])

  @doc "Leaves a multicast group. Use the same interface as for `join/3`."
  @spec leave(Handle.t(), Endpoint.t(), Endpoint.address() | pos_integer()) ::
          :ok | {:error, Error.t()}
  def leave(handle, group, interface), do: Owner.call(handle, :leave, [group, interface])
end
