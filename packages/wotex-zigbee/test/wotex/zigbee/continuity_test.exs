defmodule Wotex.Zigbee.ContinuityTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Zigbee.{Continuity, Error}
  alias Wotex.Zigbee.Continuity.{Backup, Profile, Store}
  alias Wotex.Zigbee.Network.Snapshot
  alias Wotex.Zigbee.TestContinuityStore, as: Vault

  @ieee <<8, 7, 6, 5, 4, 3, 2, 1>>
  @extended <<41::64>>
  @version {2, 0, 3, 2, 0}
  @sha256 <<35::256>>
  @device <<0, @ieee::binary, 0::little-16, 7, 9, 0>>
  @network <<0::little-16, 9, 0x1234::little-16, 0::little-16, @extended::binary, @ieee::binary,
             15>>
  @attrs [
    family: :ti_cc26x2,
    chip_revision: "qualified-cell-A",
    device_id: "source",
    version: @version,
    firmware_sha256: @sha256,
    policy_sha256: <<2::256>>,
    coordinator_ieee: @ieee,
    extended_pan_id: @extended,
    pan_id: 0x1234,
    channel: 15,
    network_key_sequence: 4
  ]

  setup do
    {:ok, source} = Profile.new(@attrs)
    pid = start_supervised!({Agent, fn -> Vault.initial(source) end})
    {:ok, store} = Store.new(Vault, pid)
    %{source: source, target: %{source | device_id: "spare"}, pid: pid, store: store}
  end

  test "inert profiles reject invalid, unknown, duplicate and copied fields", c do
    for {field, bad} <- [
          family: :other,
          device_id: "",
          chip_revision: String.duplicate("x", 65),
          version: {0, 1, 2, 3, 256},
          version: {0, 0, 0, 0, 1.0},
          firmware_sha256: nil,
          policy_sha256: <<0::255>>,
          coordinator_ieee: <<0::64>>,
          extended_pan_id: <<0xFFFFFFFFFFFFFFFF::64>>,
          pan_id: 0xFFFF,
          channel: 27,
          network_key_sequence: 1.0,
          network_key_sequence: -1,
          network_key_sequence: 256
        ] do
      assert {:error, %Error{}} = Profile.new(Keyword.put(@attrs, field, bad))
    end

    duplicate = [{:family, :ti_cc26x2} | @attrs]

    for bad <- [nil, duplicate, [{:private, :secret} | @attrs], tl(@attrs)] do
      assert {:error, %Error{}} = Profile.new(bad)
    end

    refute Profile.valid?(Map.put(c.source, :extra, true))
    refute Profile.valid?(Map.delete(c.source, :version))
    refute Profile.valid?(nil)
    assert {:error, %Error{}} = Backup.new(c.source, 0, @sha256)
    assert {:error, %Error{}} = Backup.new(c.source, 1, <<0>>)
    assert {:error, %Error{}} = Store.new(nil, make_ref())
    assert {:error, %Error{}} = Store.new(Vault, "private-canary")
    refute Store.valid?(nil)
    refute inspect(c.store) =~ inspect(c.pid)
    assert [] == Vault.history(c.pid)
  end

  test "preflight compares a pinned startup identity and exact live metadata in one epoch", c do
    epoch = make_ref()
    identity = %{owner_epoch: epoch, device_id: "source", version: @version, sha256: @sha256}

    {:ok, snapshot} =
      Snapshot.new(epoch, [
        %{phase: :device_info, payload: @device, observed_at_ms: 10},
        %{phase: :network_info, payload: @network, observed_at_ms: 11}
      ])

    assert Profile.matches?(c.source, identity, snapshot)

    for wrong <- [
          :bad,
          %{identity | owner_epoch: make_ref()},
          %{identity | sha256: nil},
          %{identity | device_id: "spare"},
          %{identity | version: {2.0, 0, 3, 2, 0}},
          Map.put(identity, :extra, true)
        ] do
      refute Profile.matches?(c.source, wrong, snapshot)
    end

    refute Profile.matches?(%{c.source | channel: 24}, identity, snapshot)
    [device, network] = snapshot.readings
    copied = put_in(device, [:value, :capabilities], 7.0)
    forged = %{snapshot | readings: [copied, network]}
    refute Snapshot.valid?(forged)
    refute Profile.matches?(c.source, identity, forged)
    assert [] == Vault.history(c.pid)
  end

  test "a sealed backup followed by one offline restore advances the durable generation", c do
    original = state(c)
    backup = publish(c)
    assert %Backup{source: source, generation: 1, sealed_sha256: digest} = backup
    assert source == c.source
    assert {:ok, ^backup} = Backup.new(c.source, 1, digest)
    assert state(c).watermark == original.watermark

    assert {:ok, %{outcome: :restored_offline, release: :confirmed, issue: nil, backup: nil}} =
             restore(c, backup)

    after_restore = state(c)
    assert after_restore.generation == 2
    assert after_restore.resident.network_out == 4_007
    assert after_restore.watermark === after_restore.resident
    assert after_restore.resident.peers[<<0x80::64>>].link_out == 76
    assert after_restore.resident.network == original.resident.network
    assert after_restore.profile == c.target
    assert after_restore.published == nil
    assert after_restore.active == nil

    assert phases(c) ==
             List.duplicate([:reserve, :prepare, :commit, :read_back, :release], 2)
             |> List.flatten()

    refute inspect(backup) =~ inspect(original.resident.network)
    refute inspect(backup) =~ "4000"
    assert {:ok, %{outcome: :refused}} = restore(c, backup)
    assert count(c, :commit) == 2
  end

  test "copied locators, incompatible hardware, policy changes and bad inputs cause no dispatch",
       c do
    backup = publish(c)
    before = phases(c)

    for target <- [
          %{c.target | chip_revision: "different"},
          %{c.target | firmware_sha256: <<9::256>>},
          %{c.target | network_key_sequence: 5},
          %{c.target | policy_sha256: <<9::256>>},
          %{c.target | extended_pan_id: <<9::64>>},
          %{c.target | coordinator_ieee: <<9::64>>}
        ] do
      assert {:error, %Error{kind: :unsupported_profile}} = restore(c, backup, target)
    end

    for malformed <- [
          nil,
          Map.delete(backup, :generation),
          Map.put(backup, :key, "private-canary"),
          %{backup | generation: 1.0},
          %{backup | generation: 0x8000000000000000}
        ] do
      assert {:error, %Error{}} = restore(c, malformed)
    end

    for timeout <- [0, -1, 1.0, 60_001, :infinity] do
      assert {:error, %Error{}} = Continuity.backup(c.store, c.source, make_ref(), timeout)
    end

    assert {:error, %Error{}} = Continuity.backup(c.store, c.source, nil, 1_000)
    assert {:error, %Error{}} = Continuity.backup(c.store, nil, make_ref(), 1_000)
    assert {:error, %Error{}} = Continuity.backup(nil, c.source, make_ref(), 1_000)

    assert {:ok, %{outcome: :refused, release: :not_started, issue: :credentials}} =
             Continuity.backup(%{c.store | adapter: __MODULE__}, c.source, make_ref(), 1_000)

    assert before == phases(c)
  end

  test "an old, substituted or previously consumed snapshot cannot be committed", c do
    first = publish(c)
    current = publish(c)

    for image <- [first, %{current | sealed_sha256: <<45::256>>}] do
      assert {:ok, %{outcome: :refused, issue: :stale_backup}} = restore(c, image)
    end

    assert {:ok, %{outcome: :restored_offline}} = restore(c, current, c.source)
    assert {:ok, %{outcome: :refused, issue: :stale_backup}} = restore(c, current)
    assert count(c, :commit) == 3
    assert state(c).generation == 3
    assert state(c).active == nil
  end

  test "radio use after export invalidates an otherwise current sealed backup", c do
    backup = publish(c)
    Agent.update(c.pid, &put_in(&1, [:watermark, :network_out], 4_001))
    assert {:ok, %{outcome: :refused, issue: :stale_backup}} = restore(c, backup)
    assert count(c, :commit) == 1
    assert state(c).watermark.network_out == 4_001
  end

  test "authorization is operation-specific and a spent grant is rejected", c do
    permission = Vault.authorize(c.pid, :backup)

    assert {:ok, %{outcome: :stored, backup: backup}} =
             Continuity.backup(c.store, c.source, permission, 1_000)

    assert {:ok, %{issue: :credential_denied}} =
             Continuity.backup(c.store, c.source, permission, 1_000)

    assert {:ok, %{issue: :credential_denied}} =
             Continuity.restore(c.store, backup, c.target, Vault.authorize(c.pid, :backup), 1_000)

    assert count(c, :prepare) == 1
    assert count(c, :release) == 3
  end

  test "a competing attempt cannot claim the coordinator or release someone else's reservation",
       c do
    backup = publish(c)
    parent = self()

    Vault.fault(c.pid, :prepare, fn intent, result ->
      send(parent, {:prepared, intent.attempt})
      assert_receive :continue, 1_000
      result
    end)

    first = Task.async(fn -> restore(c, backup) end)
    assert_receive {:prepared, attempt}
    assert {:ok, %{outcome: :refused, issue: :isolation_unconfirmed}} = restore(c, backup)
    assert state(c).active === attempt
    send(first.pid, :continue)
    assert {:ok, %{outcome: :restored_offline}} = Task.await(first)
    assert count(c, :commit) == 2
    assert state(c).active == nil
  end

  test "incomplete, mismatched and unsupported preparation always stops before commit", c do
    for {field, value, issue} <- [
          {:source, c.target, :network_mismatch},
          {:target, c.target, :network_mismatch},
          {:isolation, :unknown, :isolation_unconfirmed},
          {:joining, :open, :isolation_unconfirmed},
          {:security, :insecure_fallback, :security_mismatch},
          {:procedure, :raw_nv, :unsupported_profile},
          {:attempt, make_ref(), :continuity_unconfirmed},
          {:generation, -1, :stale_backup},
          {:generation, 0x7FFFFFFFFFFFFFFF, :stale_backup},
          {:backup, nil, :stale_backup},
          {:watermark, nil, :continuity_unconfirmed},
          {:extra, "private-canary", :continuity_unconfirmed}
        ] do
      Vault.fault(c.pid, :prepare, change(field, value))
      assert {:ok, %{outcome: :refused, issue: ^issue, release: :confirmed}} = backup(c)
    end

    Vault.fault(c.pid, :prepare, fn _, _ -> :private_canary end)
    assert {:ok, %{outcome: :refused, issue: :continuity_unconfirmed}} = backup(c)
    assert count(c, :commit) == 0
    assert state(c).active == nil
  end

  test "a store's shorter expiry bounds every remaining call, including after a late response", c do
    Vault.fault(c.pid, :reserve, fn _, {:ok, token, _} -> {:ok, token, now() + 40} end)
    Vault.fault(c.pid, :prepare, &late/2)
    assert {:ok, %{issue: :timeout, outcome: :refused}} = backup(c)
    assert [:reserve, :prepare, :release] == phases(c)
    [{_, attempt, original}, {_, attempt, shortened}, {_, attempt, nil}] = Vault.history(c.pid)
    assert shortened < original
    Vault.fault(c.pid, :prepare, nil)
    Vault.fault(c.pid, :commit, &late/2)
    assert {:ok, %{issue: :timeout, outcome: :unconfirmed, backup: nil}} = backup(c)
    assert count(c, :read_back) == 0
    assert count(c, :commit) == 1
    assert state(c).generation == 1
  end

  test "an image needs generation headroom for a subsequent import", c do
    Agent.update(c.pid, &%{&1 | generation: 0x7FFFFFFFFFFFFFFE})
    assert {:ok, %{outcome: :refused, issue: :stale_backup}} = backup(c)
    assert count(c, :commit) == 0
  end

  test "an abandoned preparation cannot authorize another caller", c do
    parent = self()

    Vault.fault(c.pid, :prepare, fn intent, _ ->
      send(parent, {:holding, intent.attempt})
      assert_receive :never, 1_000
    end)

    worker = spawn(fn -> backup(c) end)
    monitor = Process.monitor(worker)
    assert_receive {:holding, attempt}
    Process.exit(worker, :kill)
    assert_receive {:DOWN, ^monitor, :process, ^worker, :killed}
    assert state(c).active == attempt
    assert {:ok, %{issue: :isolation_unconfirmed}} = backup(c)
    assert state(c).active == attempt
    assert count(c, :commit) == 0
  end

  test "a forged reservation or an expired grant cannot begin preparation", c do
    for {token, duration} <- [{:foreign, 1_000}, {:valid, -1}] do
      Vault.fault(c.pid, :reserve, fn intent, _ ->
        attempt = if token == :valid, do: intent.attempt, else: make_ref()
        {:ok, attempt, now() + duration}
      end)

      assert {:ok, %{outcome: :refused}} = backup(c)
    end

    assert count(c, :prepare) == 0
    assert state(c).active == nil
  end

  test "a change between staging and commit is rejected by the independent durable check", c do
    Vault.fault(c.pid, :prepare, fn _, result ->
      Agent.update(c.pid, &put_in(&1, [:watermark, :network_out], 4_002))
      result
    end)

    assert {:ok, %{outcome: :unconfirmed, issue: :continuity_unconfirmed}} = backup(c)
    assert state(c).generation == 0
    assert count(c, :commit) == 1
    assert count(c, :read_back) == 0
    assert count(c, :release) == 1
  end

  test "an incomplete or wrong independent readback never proves a successful commit", c do
    for {field, value} <- [
          status: :retired,
          target: c.target,
          backup: nil,
          attempt: make_ref(),
          resident: :lost,
          watermark: :unknown,
          joining: :open,
          generation: 0,
          security: :downgraded,
          extra: true
        ] do
      Vault.fault(c.pid, :read_back, change(field, value))

      assert {:ok, %{outcome: :unconfirmed, issue: :continuity_unconfirmed, backup: nil}} =
               backup(c)
    end

    assert state(c).generation == 10
    assert count(c, :release) == 10
    assert count(c, :commit) == 10
  end

  test "private callback failures are redacted and ambiguous changes are never repeated", c do
    for phase <- [:reserve, :prepare, :commit, :read_back, :release],
        effect <- [:raise, :exit, :throw, :malformed] do
      before = count(c, :release)
      Vault.fault(c.pid, phase, fn _, _ -> fault(effect) end)
      assert {:ok, result} = backup(c)
      refute inspect(result) =~ "private-canary"
      assert count(c, :release) == before + 1

      case phase do
        :release -> assert %{outcome: :stored, release: :unconfirmed} = result
        early when early in [:reserve, :prepare] -> assert result.outcome == :refused
        _ -> assert %{outcome: :unconfirmed, backup: nil} = result
      end

      assert state(c).active == nil
      Vault.fault(c.pid, phase, nil)
    end

    assert count(c, :commit) == 12
  end

  test "recovery requires a different extended PAN and fresh credentials, with no automatic join",
       c do
    old = publish(c)
    prior = state(c)
    grant = Vault.authorize(c.pid, :rekey_and_reenroll)
    target = %{c.target | extended_pan_id: <<17::64>>, network_key_sequence: 0}

    assert {:error, %Error{kind: :unsupported_profile}} =
             Continuity.rekey_and_reenroll(c.store, c.source, c.target, grant, 1_000)

    assert {:ok, %{outcome: :refused, issue: :credential_denied}} =
             Continuity.rekey_and_reenroll(
               c.store,
               c.source,
               target,
               Vault.authorize(c.pid, :restore),
               1_000
             )

    assert {:ok, %{outcome: :reenrollment_required, backup: nil, release: :confirmed}} =
             Continuity.rekey_and_reenroll(c.store, c.source, target, grant, 1_000)

    assert state(c).profile == target
    assert state(c).resident.network != prior.resident.network
    assert state(c).resident.peers == %{}
    assert state(c).published == nil
    assert {:ok, %{outcome: :refused}} = restore(c, old)
    assert count(c, :commit) == 2
  end

  defp state(c), do: Agent.get(c.pid, & &1)
  defp now, do: System.monotonic_time(:millisecond)
  defp phases(c), do: Enum.map(Vault.history(c.pid), &elem(&1, 0))
  defp count(c, phase), do: Enum.count(phases(c), &(&1 == phase))

  defp backup(c), do: Continuity.backup(c.store, c.source, Vault.authorize(c.pid, :backup), 1_000)

  defp publish(c) do
    assert {:ok, %{outcome: :stored, backup: backup, issue: nil, release: :confirmed}} = backup(c)
    backup
  end

  defp restore(c, backup, target \\ nil),
    do:
      Continuity.restore(
        c.store,
        backup,
        target || c.target,
        Vault.authorize(c.pid, :restore),
        1_000
      )

  defp change(field, value), do: fn _, {:ok, response} -> {:ok, Map.put(response, field, value)} end

  defp late(intent, result) do
    Process.sleep(max(0, intent.deadline_ms - now()) + 1)
    result
  end

  defp fault(:raise), do: raise("private-canary")
  defp fault(:exit), do: exit("private-canary")
  defp fault(:throw), do: throw("private-canary")
  defp fault(:malformed), do: {:bad, "private-canary"}
end
