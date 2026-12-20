defmodule Wotex.UDP do
  @moduledoc """
  Bounded UDP datagrams through an explicitly started, caller-owned process.

  Constructing an `Endpoint` or `Config` performs no I/O. `open/1` starts an
  owner linked to the caller and returns an opaque `Handle`. A long-lived
  consumer can instead put `child_spec/2` under its supervisor and obtain a
  handle from the started owner with `handle/1`. The consumer owns shutdown.

      {:ok, local} = Wotex.UDP.Endpoint.bind({127, 0, 0, 1}, 0)
      {:ok, config} = Wotex.UDP.Config.new(local: local)
      {:ok, handle} = Wotex.UDP.open(config)
      {:ok, bound} = Wotex.UDP.local(handle)
      :ok = Wotex.UDP.close(handle)

  Calls on an old epoch fail with `:stale_handle`, and calls after the owner
  dies fail with `:owner_lost`. Passive receives bound datagram size, count
  and elapsed time. No listener, automatic retry or payload decoder runs.
  The owner cancels waits when an admitted caller dies. An admitted close
  cancels pending calls with `:closed` before releasing the socket. Close shares
  the finite call budget and may return `:overload`.
  A zero timeout polls the socket only when no request is pending. It allows
  at most 100 ms for owner handoff, capped by the configured `max_timeout_ms`, and
  starts no socket wait. A busy owner returns `:timeout` or, at a full
  admission ceiling, `:overload`.
  UDP send success is local OS acceptance, not remote delivery.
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

  @doc "Gets a local owner's immutable handle without queueing a mailbox request."
  @spec handle(pid()) :: result(Handle.t())
  def handle(owner), do: Owner.handle(owner)

  @doc "Closes the socket and memberships, then confirms owner exit before returning."
  @spec close(Handle.t()) :: :ok | {:error, Error.t()}
  def close(handle), do: Owner.call(handle, :close, [])

  @doc "Returns the bound local endpoint, including an OS-assigned port."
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

  @doc "Receives at most `count` datagrams within one total deadline."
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

  @doc "Leaves a multicast group on the interface previously used to join."
  @spec leave(Handle.t(), Endpoint.t(), Endpoint.address() | pos_integer()) ::
          :ok | {:error, Error.t()}
  def leave(handle, group, interface), do: Owner.call(handle, :leave, [group, interface])
end
