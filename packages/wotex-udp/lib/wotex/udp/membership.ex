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

  def configure(handle, :linux_ipv4),
    do: :socket.setopt_native(handle, {:ip, @ip_multicast_all}, 0)

  def configure(handle, :linux_ipv6) do
    with :ok <- :socket.setopt_native(handle, {:ipv6, @ipv6_multicast_all}, 0) do
      :socket.setopt(handle, :ipv6, :recvpktinfo, true)
    end
  end

  # Linux can still deliver a joined IPv6 group on a different link. Keep
  # exact group/index pairs with the sole socket owner, independent of port.
  @doc "Allocates private group tracking only when packets require an interface check."
  @spec new(mode()) :: {:ok, t()} | {:error, :enobufs}
  def new(:linux_ipv6) do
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
         :ok <- change.() do
      case option do
        :add_membership -> :ets.insert(table, {key})
        :drop_membership -> :ets.delete(table, key)
      end

      :ok
    end
  end

  defp capacity(_, :drop_membership), do: :ok

  defp capacity(table, :add_membership) do
    if :ets.info(table, :size) < @limit, do: :ok, else: {:error, :enobufs}
  end

  @doc "Checks destination and incoming interface before extracting a datagram."
  @spec packet(t(), map()) :: {:ok, {map(), binary()}} | {:error, Error.t()}
  def packet(table, %{
        flags: [],
        addr: source,
        iov: [data],
        ctrl: [%{level: :ipv6, type: :pktinfo, value: %{addr: address, ifindex: index}}]
      })
      when is_binary(data) and tuple_size(address) == 8 and index in 1..2_147_483_647 do
    if admitted?(table, address, index) do
      {:ok, {source, data}}
    else
      {:error, %Error{kind: :membership_mismatch, operation: :recv}}
    end
  end

  def packet(_, %{flags: flags}) do
    if :trunc in flags do
      {:error, %Error{kind: :datagram_too_large, operation: :datagram}}
    else
      {:error, %Error{kind: :unsupported_feature, operation: :recv}}
    end
  end

  defp admitted?(table, {first, _, _, _, _, _, _, _} = group, index)
       when first in 0xFF00..0xFFFF do
    :ets.member(table, %{multiaddr: group, interface: index})
  end

  # No IPv4 group can be joined through an IPv6 endpoint.
  defp admitted?(_, {0, 0, 0, 0, 0, 0xFFFF, first, _}, _) when first in 0xE000..0xEFFF,
    do: false

  defp admitted?(_, _, _), do: true
end
