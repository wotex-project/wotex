defmodule Wotex.UDP.Membership do
  @moduledoc false

  alias Wotex.UDP.{Endpoint, Error}

  @type mode :: :default | :linux_ipv4 | :linux_ipv6
  @type t :: :ets.tid() | nil

  @limit 256

  # Restrict wildcard and group binds. Unicast addresses cannot bind the
  # multicast destination. The numeric options below are Linux UAPI values.
  @doc "Selects the receive policy from the actual host and the validated bind address."
  @spec mode({atom(), atom()}, Endpoint.t()) :: mode()
  def mode({:unix, :linux}, %Endpoint{address: {a, _, _, _} = addr})
      when addr == {0, 0, 0, 0} or a in 224..239, do: :linux_ipv4

  def mode({:unix, :linux}, %Endpoint{address: {a, _, _, _, _, _, _, _} = addr})
      when addr == {0, 0, 0, 0, 0, 0, 0, 0} or a in 0xFF00..0xFFFF, do: :linux_ipv6

  def mode(_, _), do: :default

  @ip_multicast_all 49
  @ipv6_multicast_all 29

  @doc "Applies the selected socket options before binding, propagating any refusal."
  @spec configure(:socket.socket(), mode()) :: :ok | {:error, term()}
  def configure(_, :default), do: :ok

  def configure(handle, :linux_ipv4) do
    with :ok <- :socket.setopt_native(handle, {:ip, @ip_multicast_all}, 0) do
      :socket.setopt(handle, :ip, :pktinfo, true)
    end
  end

  def configure(handle, :linux_ipv6) do
    with :ok <- :socket.setopt_native(handle, {:ipv6, @ipv6_multicast_all}, 0) do
      :socket.setopt(handle, :ipv6, :recvpktinfo, true)
    end
  end

  # Leaving does not retract a packet already queued by Linux. Keep exact
  # group/index pairs with the sole socket owner, independent of port.
  @doc "Allocates private group tracking only when packets require an interface check."
  @spec new(mode()) :: {:ok, t()} | {:error, :enobufs}
  def new(mode) when mode in [:linux_ipv4, :linux_ipv6] do
    {:ok, :ets.new(__MODULE__, [:private, :set])}
  rescue
    SystemLimitError -> {:error, :enobufs}
  end

  def new(_), do: {:ok, nil}

  @doc "Checks that only the live socket owner can use its membership table."
  @spec owned(t()) :: :ok | {:error, :closed | :eperm}
  def owned(nil), do: :ok

  def owned(table) do
    case :ets.info(table, :owner) do
      owner when owner == self() -> :ok
      :undefined -> {:error, :closed}
      _ -> {:error, :eperm}
    end
  end

  @doc "Releases the owner’s private membership table on explicit close."
  @spec close(t()) :: :ok | {:error, :closed | :eperm}
  def close(nil), do: :ok

  def close(table) do
    with :ok <- owned(table) do
      :ets.delete(table)
      :ok
    end
  end

  @doc "Admits a kernel change and records its effect only on success."
  @spec change(t(), :add_membership | :drop_membership, map(), (-> :ok | {:error, term()})) ::
          :ok | {:error, term()}
  def change(nil, _, _, change), do: change.()

  def change(table, option, key, change) do
    with :ok <- owned(table),
         :ok <- capacity(table, option),
         {:ok, binding} <- membership_key(key),
         :ok <- check_leave(table, option, binding, key.interface),
         :ok <- change.() do
      case option do
        :add_membership -> :ets.insert(table, {binding, key.interface})
        :drop_membership -> :ets.delete(table, binding)
      end

      :ok
    end
  end

  # The IPv4 membership call names a local address. The receive control
  # message names an ingress index. Its preferred reply address (spec_dst)
  # can belong to a different interface and is never the membership key.
  defp membership_key(%{interface: address} = key) when tuple_size(address) == 4 do
    with {:ok, interfaces} <- :net.getifaddrs(:inet),
         {:ok, name} <- interface_name(interfaces, address),
         {:ok, index} when index in 1..2_147_483_647 <- :net.if_name2index(name) do
      {:ok, %{key | interface: index}}
    else
      {:error, reason} -> {:error, reason}
      _ -> {:error, :eaddrnotavail}
    end
  catch
    :error, :notsup -> {:error, :enotsup}
  end

  defp membership_key(key), do: {:ok, key}

  @doc false
  @spec interface_name([map()], :inet.ip4_address()) ::
          {:ok, charlist()} | {:error, :eaddrnotavail}
  def interface_name(interfaces, address) do
    matches =
      for %{name: name, addr: %{family: :inet, addr: ^address}} <- interfaces, do: name

    case Enum.uniq(matches) do
      [name] -> {:ok, name}
      _ -> {:error, :eaddrnotavail}
    end
  end

  defp check_leave(table, :drop_membership, binding, requested) when is_tuple(requested) do
    case :ets.lookup(table, binding) do
      [{^binding, ^requested}] -> :ok
      _ -> {:error, :eaddrnotavail}
    end
  end

  defp check_leave(_, _, _, _), do: :ok

  defp capacity(_, :drop_membership), do: :ok

  defp capacity(table, :add_membership) do
    if :ets.info(table, :size) < @limit, do: :ok, else: {:error, :enobufs}
  end

  @doc "Checks destination and incoming interface before extracting a datagram."
  @spec packet(t(), map()) :: {:ok, {map(), binary()}} | {:error, Error.t()}
  def packet(table, %{
        flags: [],
        addr: %{family: :inet} = source,
        iov: [data],
        ctrl: [%{level: :ip, type: :pktinfo, value: %{addr: address, ifindex: index}}]
      })
      when is_binary(data) and tuple_size(address) == 4 and index in 1..2_147_483_647,
      do: deliver(table, address, index, source, data)

  def packet(table, %{
        flags: [],
        addr: %{family: :inet6} = source,
        iov: [data],
        ctrl: [%{level: :ipv6, type: :pktinfo, value: %{addr: address, ifindex: index}}]
      })
      when is_binary(data) and tuple_size(address) == 8 and index in 1..2_147_483_647,
      do: deliver(table, address, index, source, data)

  def packet(_, %{flags: flags}) do
    if :trunc in flags do
      {:error, %Error{kind: :datagram_too_large, operation: :datagram}}
    else
      {:error, %Error{kind: :unsupported_feature, operation: :recv}}
    end
  end

  defp deliver(table, address, index, source, data) do
    if admitted?(table, address, index) do
      {:ok, {source, data}}
    else
      {:error, %Error{kind: :membership_mismatch, operation: :recv}}
    end
  end

  defp admitted?(table, {first, _, _, _} = group, index) when first in 224..239,
    do: :ets.member(table, %{multiaddr: group, interface: index})

  defp admitted?(table, {first, _, _, _, _, _, _, _} = group, index)
       when first in 0xFF00..0xFFFF do
    :ets.member(table, %{multiaddr: group, interface: index})
  end

  # No IPv4 group can be joined through an IPv6 endpoint.
  defp admitted?(_, {0, 0, 0, 0, 0, 0xFFFF, first, _}, _) when first in 0xE000..0xEFFF,
    do: false

  defp admitted?(_, _, _), do: true
end
