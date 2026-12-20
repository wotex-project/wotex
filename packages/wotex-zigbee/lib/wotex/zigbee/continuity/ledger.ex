defmodule Wotex.Zigbee.Continuity.Ledger do
  @moduledoc false

  # All comparisons run in the calling custody process. Keys are identified
  # only by transaction-local references assigned by the trusted adapter.
  @max 0xFFFFFFFF
  @max_peers 256

  @doc false
  @spec check(atom(), term(), term(), term()) ::
          :ok | :counter_exhausted | :stale_backup | :continuity_unconfirmed
  def check(:rekey_and_reenroll, previous, nil, next) do
    with :ok <- validate(previous),
         :ok <- validate(next),
         true <- next.peers == %{} and next.network not in keys(previous) do
      headroom(next, 0)
    else
      _ -> :continuity_unconfirmed
    end
  end

  def check(operation, previous, image, next) when operation in [:backup, :restore] do
    with :ok <- validate(previous),
         :ok <- validate(image),
         :ok <- validate(next),
         :ok <- compare(previous, image, 0),
         :ok <- advance(operation, image, next) do
      headroom(next, if(operation == :backup, do: 1, else: 0))
    end
  end

  def check(_, _, _, _), do: :continuity_unconfirmed

  defp advance(:backup, image, image), do: :ok
  defp advance(:restore, image, next), do: compare(image, next, 1)
  defp advance(_, _, _), do: :continuity_unconfirmed

  defp compare(before, later, increment) do
    cond do
      before.network != later.network or map_size(before.peers) != map_size(later.peers) ->
        :continuity_unconfirmed

      later.network_out < before.network_out + increment ->
        :stale_backup

      true ->
        Enum.reduce_while(before.peers, :ok, fn {ieee, peer}, _ ->
          case compare_peer(peer, Map.get(later.peers, ieee), increment) do
            :ok -> {:cont, :ok}
            issue -> {:halt, issue}
          end
        end)
    end
  end

  defp compare_peer(%{link: link} = before, %{link: link} = later, increment) do
    if later.network_in >= before.network_in and later.link_in >= before.link_in and
         later.link_out >= before.link_out + increment,
       do: :ok,
       else: :stale_backup
  end

  defp compare_peer(_, _, _), do: :continuity_unconfirmed

  defp validate(%{network: key, network_out: count, peers: peers} = ledger)
       when map_size(ledger) == 3 and is_reference(key) and count in 0..@max and
              map_size(peers) <= @max_peers and not is_map_key(peers, :__struct__) do
    if Enum.all?(peers, &valid_peer?/1) and
         MapSet.size(MapSet.new(keys(ledger))) == map_size(peers) + 1,
       do: :ok,
       else: :continuity_unconfirmed
  end

  defp validate(_), do: :continuity_unconfirmed

  defp valid_peer?(
         {<<ieee::64>>,
          %{link: link, network_in: network_in, link_in: link_in, link_out: link_out} = peer}
       )
       when map_size(peer) == 4 and ieee not in [0, 0xFFFFFFFFFFFFFFFF] and is_reference(link),
       do: Enum.all?([network_in, link_in, link_out], &(is_integer(&1) and &1 in 0..@max))

  defp valid_peer?(_), do: false

  defp keys(ledger), do: [ledger.network | Enum.map(ledger.peers, fn {_, peer} -> peer.link end)]

  # A published image needs room for a later strict transmit advance
  # as well as a usable counter after import.
  defp headroom(ledger, reserved) do
    if ledger.network_out + reserved >= @max or Enum.any?(ledger.peers, &exhausted?(&1, reserved)),
      do: :counter_exhausted,
      else: :ok
  end

  defp exhausted?({_, peer}, reserved),
    do: peer.link_out + reserved >= @max or @max in [peer.network_in, peer.link_in]
end
