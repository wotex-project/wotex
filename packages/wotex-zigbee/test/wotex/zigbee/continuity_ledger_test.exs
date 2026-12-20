defmodule Wotex.Zigbee.ContinuityLedgerTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Zigbee.Continuity.Ledger

  @a <<1::64>>
  @b <<2::64>>
  @last 0xFFFFFFFF

  test "a restore advances both transmit classes and never rewinds an inbound floor" do
    prior = ledger()
    image = advance(prior)
    next = advance(image)
    assert :ok = Ledger.check(:backup, prior, image, image)
    assert :ok = Ledger.check(:restore, prior, image, next)
    assert :stale_backup = Ledger.check(:restore, image, prior, next)
    assert :stale_backup = Ledger.check(:restore, prior, image, image)
    assert :continuity_unconfirmed = Ledger.check(:backup, prior, image, next)

    for member <- [@a, @b], field <- [:network_in, :link_in, :link_out] do
      stale = put_in(image, [:peers, member, field], 0)
      assert :stale_backup = Ledger.check(:backup, prior, stale, stale)
      assert :stale_backup = Ledger.check(:restore, prior, stale, next)
      rewind = put_in(next, [:peers, member, field], 0)
      assert :stale_backup = Ledger.check(:restore, prior, image, rewind)
    end

    reused = put_in(next, [:peers, @b, :link_out], image.peers[@b].link_out)
    assert :stale_backup = Ledger.check(:restore, prior, image, reused)
  end

  test "identity, link associations and complete scoped inventory must match" do
    image = ledger()
    next = advance(image)
    peers = next.peers

    for bad <- [
          %{next | network: make_ref()},
          %{next | peers: Map.delete(peers, @b)},
          %{next | peers: %{@a => peers[@b], @b => peers[@a]}},
          %{next | peers: %{@a => peers[@a], <<3::64>> => peers[@b]}},
          put_in(next, [:peers, @b, :link], next.network),
          put_in(next, [:peers, @b, :link], peers[@a].link),
          put_in(next, [:peers, @b, :link], make_ref())
        ] do
      assert :continuity_unconfirmed = Ledger.check(:restore, image, image, bad)
    end
  end

  test "the private representation is closed and bounded before comparison" do
    value = ledger()
    peer = value.peers[@a]

    for bad <- [
          :missing,
          Map.put(value, :extra, true),
          %{value | network: <<0::128>>},
          %{value | peers: []},
          %{value | peers: %{__struct__: Dummy}},
          %{value | peers: %{<<0::64>> => peer}},
          %{value | peers: %{<<0xFFFFFFFFFFFFFFFF::64>> => peer}},
          %{value | peers: %{@a => Map.put(peer, :unknown, 0)}},
          %{value | peers: %{@a => Map.delete(peer, :link_in)}},
          put_in(value, [:peers, @a, :link], <<0::128>>),
          put_in(value, [:peers, @a, :link_in], 0.0),
          put_in(value, [:peers, @a, :network_in], -1),
          put_in(value, [:peers, @a, :link_out], @last + 1)
        ] do
      assert :continuity_unconfirmed = Ledger.check(:backup, bad, bad, bad)
    end

    full = %{value | peers: Map.new(1..256, &{<<&1::64>>, %{peer | link: make_ref()}})}
    assert :ok = Ledger.check(:backup, full, full, full)
    over = put_in(full, [:peers, <<257::64>>], peer)
    assert :continuity_unconfirmed = Ledger.check(:backup, over, over, over)
  end

  test "counter exhaustion is refused before wrap even when the remaining step fits" do
    value = ledger()

    for path <- [[:network_out] | Enum.map([:network_in, :link_in, :link_out], &[:peers, @a, &1])] do
      boundary = put_in(value, path, @last - 1)
      last = put_in(value, path, @last)
      wrapped = put_in(value, path, 0)
      room = put_in(value, path, @last - 2)
      assert :ok = Ledger.check(:backup, room, room, room)
      expected = if List.last(path) in [:network_out, :link_out], do: :counter_exhausted, else: :ok
      assert Ledger.check(:backup, boundary, boundary, boundary) == expected
      assert :counter_exhausted = Ledger.check(:backup, boundary, last, last)
      assert :stale_backup = Ledger.check(:backup, last, wrapped, wrapped)
    end

    high = %{value | network_out: @last - 1}
    assert :counter_exhausted = Ledger.check(:restore, high, high, advance(high))

    assert :continuity_unconfirmed =
             Ledger.check(:restore, value, value, %{value | network_out: @last + 1})
  end

  test "only explicit recovery may start an empty cohort with a fresh network key" do
    value = ledger()
    replacement = %{network: make_ref(), network_out: 0, peers: %{}}
    assert :ok = Ledger.check(:rekey_and_reenroll, value, nil, replacement)
    assert :continuity_unconfirmed = Ledger.check(:rekey_and_reenroll, value, value, replacement)
    assert :continuity_unconfirmed = Ledger.check(:rekey_and_reenroll, value, nil, value)

    for key <- [value.network, value.peers[@a].link, value.peers[@b].link] do
      assert :continuity_unconfirmed =
               Ledger.check(:rekey_and_reenroll, value, nil, %{replacement | network: key})
    end
  end

  defp ledger do
    peer = %{link: make_ref(), network_in: 20, link_in: 30, link_out: 40}
    %{network: make_ref(), network_out: 10, peers: %{@a => peer, @b => %{peer | link: make_ref()}}}
  end

  defp advance(value) do
    peers =
      Map.new(value.peers, fn {ieee, peer} -> {ieee, %{peer | link_out: peer.link_out + 1}} end)

    %{value | network_out: value.network_out + 1, peers: peers}
  end
end
