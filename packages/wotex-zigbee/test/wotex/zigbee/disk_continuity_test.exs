Code.require_file("../../support/continuity_files.ex", __DIR__)
Code.require_file("../../support/disk_continuity_store.ex", __DIR__)

defmodule Wotex.Zigbee.DiskContinuityTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Zigbee.Continuity
  alias Wotex.Zigbee.Continuity.{Profile, Store}
  alias Wotex.Zigbee.DiskContinuityStore, as: Disk
  alias Wotex.Zigbee.TestContinuityFiles, as: Files

  @moduletag :tmp_dir
  @moduletag capture_log: true

  setup %{tmp_dir: root} do
    {:ok, source} =
      Profile.new(
        family: :ti_cc26x2,
        chip_revision: "fixture",
        device_id: "offline",
        version: {2, 0, 3, 2, 0},
        firmware_sha256: <<41::256>>,
        policy_sha256: <<42::256>>,
        coordinator_ieee: <<22::64>>,
        extended_pan_id: <<88::64>>,
        pan_id: 0x1234,
        channel: 15,
        network_key_sequence: 4
      )

    target = %{source | device_id: "spare"}
    recovery = %{target | extended_pan_id: <<89::64>>, pan_id: 0x2345}
    vault = Files.create!(root, source)
    transmit = %{network: 641, links: %{<<1::64>> => 91, <<2::64>> => 113}}

    options = %{
      vault: vault,
      admin: self(),
      profiles: [source, target, recovery],
      transmit: transmit
    }

    open(%{source: source, target: target, recovery: recovery, vault: vault, options: options})
  end

  test "a sealed image survives store loss and advances the allocated transmit counters exactly once",
       ctx do
    backup = publish(ctx)
    assert backup.generation == 1
    row = Files.current!(ctx.vault)
    assert row.watermark === row.resident
    assert row.backup === backup

    paths =
      Path.wildcard(Path.join(ctx.vault.root, "objects/*")) ++
        Path.wildcard(Path.join(ctx.vault.root, "records/*/record"))

    assert length(paths) >= 5
    status = :sys.get_status(ctx.pid)

    for secret <- [ctx.vault.key, row.resident.network, row.resident.peers[<<1::64>>].link] do
      refute :erlang.term_to_binary(backup) =~ secret
      refute :erlang.term_to_binary(status) =~ secret

      for path <- paths do
        refute File.read!(path) =~ secret
      end
    end

    next = restart(ctx)

    assert {:ok, %{outcome: :restored_offline, release: :confirmed, backup: nil}} =
             restore(next, backup)

    current = Files.current!(ctx.vault)
    assert current.generation == 2 and current.status == :consumed
    assert current.profile == ctx.target
    assert current.resident == current.watermark
    assert current.resident.network_out == ctx.options.transmit.network
    assert current.resident.network == row.resident.network

    for {id, slot} <- ctx.options.transmit.links do
      assert current.resident.peers[id] == %{row.resident.peers[id] | link_out: slot}
    end

    assert {:ok, %{outcome: :refused}} = restore(next, backup)
    assert Files.current!(ctx.vault) == current
  end

  test "a prior locator, changed image and corrupt latest record cannot select an older generation",
       ctx do
    old = publish(ctx)
    current = publish(ctx)
    assert {:ok, %{outcome: :refused}} = restore(ctx, old)
    assert {:ok, %{outcome: :refused}} = restore(ctx, %{old | generation: 2})

    image = Files.object(ctx.vault, current.sealed_sha256)
    File.write!(image, File.read!(Files.object(ctx.vault, old.sealed_sha256)))
    assert {:ok, %{outcome: :refused}} = restore(ctx, current)
    assert Files.current!(ctx.vault).generation == 2

    record = Files.record(ctx.vault, 2)
    File.write!(record, File.read!(Files.record(ctx.vault, 1)))
    next = restart(ctx)
    assert {:ok, %{outcome: :refused}} = backup(next)
    refute File.exists?(Files.record(ctx.vault, 3))
  end

  test "a missing committed record must not reopen an already consumed image", ctx do
    locator = publish(ctx)
    assert {:ok, %{outcome: :restored_offline}} = restore(ctx, locator, ctx.source)
    File.rm!(Files.record(ctx.vault, 2))
    next = restart(ctx)
    assert {:ok, %{outcome: :refused}} = restore(next, locator, ctx.source)
    refute File.exists?(Files.record(ctx.vault, 2))
  end

  test "a valid sealed image cannot displace a later private watermark", ctx do
    initial = Files.current!(ctx.vault)
    image = Files.snapshot!(ctx.vault, ctx.source, 1, initial.resident)
    used = put_in(initial.resident, [:peers, <<2::64>>, :link_out], 43)
    stage = Files.stage!(ctx.vault, 1, ctx.source, :published, used, image)
    :ok = Files.publish!(ctx.vault, stage)
    assert {:ok, %{outcome: :refused}} = restore(ctx, image)
    assert Files.current!(ctx.vault).generation == 1
    assert Files.current!(ctx.vault).watermark == used
  end

  test "an exhausted allocation cannot be used for a second import", ctx do
    first = publish(ctx)
    assert {:ok, %{outcome: :restored_offline}} = restore(ctx, first, ctx.source)
    second = publish(ctx)
    assert {:ok, %{outcome: :refused}} = restore(ctx, second, ctx.source)
    assert Files.current!(ctx.vault).generation == 3
  end

  test "an active reservation excludes competitors and fences a dead caller", ctx do
    parent = self()
    intent = intent(ctx, 5_000)

    {owner, ref} =
      spawn_monitor(fn ->
        receive do
          {:permit, grant} ->
            {:ok, _, _} = Disk.reserve(ctx.pid, grant, intent)
            {:ok, _} = Disk.prepare(ctx.pid, intent)
            send(parent, :reserved)
        end

        receive do
          :stop -> :ok
        end
      end)

    send(owner, {:permit, Disk.permit(ctx.pid, owner, :backup, ctx.source, ctx.source, nil)})

    try do
      assert_receive :reserved, 1_000
      assert {:error, {:shutdown, :claimed}} = GenServer.start(Disk, ctx.options)
      assert {:error, :refused} = Disk.commit(ctx.pid, intent)
      assert :ok = Disk.release(ctx.pid, intent.attempt)
      assert {:ok, %{issue: :isolation_unconfirmed, outcome: :refused}} = backup(ctx)
    after
      Process.exit(owner, :kill)
    end

    assert_receive {:DOWN, ^ref, :process, ^owner, :killed}, 1_000
    assert publish(ctx).generation == 1
  end

  test "grant scope, one-use and expiration are independent of release", ctx do
    grant = permit(ctx)

    assert {:ok, %{issue: :credential_denied}} =
             Continuity.backup(ctx.store, ctx.target, grant, 1_000)

    assert {:ok, %{issue: :credential_denied}} =
             Continuity.backup(ctx.store, ctx.source, grant, 1_000)

    intent = intent(ctx, 150)
    assert {:ok, _, _} = Disk.reserve(ctx.pid, permit(ctx), intent)
    assert {:ok, _} = Disk.prepare(ctx.pid, intent)
    timer = Process.send_after(self(), :past_deadline, intent.deadline_ms + 1, abs: true)
    assert_receive :past_deadline, 1_000
    assert Process.read_timer(timer) == false
    assert {:error, :refused} = GenServer.call(ctx.pid, {:commit, intent})
    assert publish(ctx).generation == 1
  end

  test "a staged image is checked again immediately before publication", ctx do
    intent = intent(ctx, 5_000)
    assert {:ok, _, _} = Disk.reserve(ctx.pid, permit(ctx), intent)
    {:ok, prepared} = Disk.prepare(ctx.pid, intent)
    File.write!(Files.object(ctx.vault, prepared.backup.sealed_sha256), "changed")
    assert {:error, :refused} = Disk.commit(ctx.pid, intent)
    assert Files.current!(ctx.vault).generation == 0
    assert publish(ctx).generation == 1
  end

  test "a crash before publication leaves the previous generation authoritative", ctx do
    backup = publish(ctx)
    next = interrupt(ctx, :before_publication, fn -> restore(ctx, backup) end)
    assert Files.current!(ctx.vault).generation == 1
    assert {:ok, %{outcome: :restored_offline}} = restore(next, backup)
    assert Files.current!(ctx.vault).generation == 2
  end

  test "store loss between the generation fence and publication quarantines both operations", ctx do
    locator = publish(ctx)
    next = interrupt(ctx, :after_fence, fn -> restore(ctx, locator, ctx.source) end)
    assert File.dir?(Path.dirname(Files.record(ctx.vault, 2)))
    refute File.exists?(Files.record(ctx.vault, 2))
    assert {:ok, %{outcome: :refused}} = restore(next, locator, ctx.source)
    assert {:ok, %{outcome: :refused}} = backup(next)
    refute File.exists?(Files.record(ctx.vault, 3))
  end

  test "a crash after publication consumes the image even without acknowledgement", ctx do
    backup = publish(ctx)
    next = interrupt(ctx, :after_publication, fn -> restore(ctx, backup, ctx.source) end)
    assert %{status: :consumed, generation: 2} = Files.current!(ctx.vault)
    assert {:ok, %{outcome: :refused}} = restore(next, backup, ctx.source)
    assert Files.current!(ctx.vault).generation == 2
  end

  test "concurrent restores of the same locator leave one committed import", ctx do
    backup = publish(ctx)

    tasks =
      for _ <- 1..12 do
        Task.async(fn ->
          receive do
            {:restore, grant} -> Continuity.restore(ctx.store, backup, ctx.source, grant, 5_000)
          end
        end)
      end

    grants =
      Enum.map(tasks, &Disk.permit(ctx.pid, &1.pid, :restore, ctx.source, ctx.source, backup))

    for {task, grant} <- Enum.zip(tasks, grants), do: send(task.pid, {:restore, grant})

    assert Enum.frequencies_by(Task.await_many(tasks), fn {:ok, receipt} -> receipt.outcome end) ==
             %{restored_offline: 1, refused: 11}

    assert Files.current!(ctx.vault).generation == 2
  end

  test "retirement requires an independent grant and publishes no enrolled peers", ctx do
    image = publish(ctx)
    before = Files.current!(ctx.vault)

    assert {:ok, %{outcome: :refused}} =
             Continuity.rekey_and_reenroll(ctx.store, ctx.source, ctx.recovery, permit(ctx), 5_000)

    grant = Disk.permit(ctx.pid, self(), :rekey_and_reenroll, ctx.source, ctx.recovery, nil)

    assert {:ok, %{outcome: :reenrollment_required, backup: nil}} =
             Continuity.rekey_and_reenroll(ctx.store, ctx.source, ctx.recovery, grant, 5_000)

    row = Files.current!(ctx.vault)
    assert row.status == :retired and row.generation == 2 and row.profile == ctx.recovery
    assert row.resident.peers == %{} and row.resident.network != before.resident.network
    assert {:ok, %{outcome: :refused}} = restore(restart(ctx), image)
  end

  defp open(ctx) do
    pid = start_supervised!({Disk, ctx.options}, id: make_ref())
    {:ok, store} = Store.new(Disk, pid)
    Map.merge(ctx, %{pid: pid, store: store})
  end

  defp interrupt(ctx, point, operation) do
    :ok = Disk.interrupt(ctx.pid, point)
    ref = Process.monitor(ctx.pid)
    assert {:ok, %{outcome: :unconfirmed, release: :unconfirmed, backup: nil}} = operation.()
    recover(ctx, ref)
  end

  defp restart(ctx) do
    ref = Process.monitor(ctx.pid)
    Process.exit(ctx.pid, :kill)
    recover(ctx, ref)
  end

  defp recover(ctx, ref) do
    assert_receive {:DOWN, ^ref, :process, _, :killed}, 1_000
    assert {:error, {:shutdown, :claimed}} = GenServer.start(Disk, ctx.options)
    Disk.release_claim!(ctx.vault, ctx.pid)
    open(ctx)
  end

  defp intent(ctx, milliseconds) do
    %{
      attempt: make_ref(),
      operation: :backup,
      source: ctx.source,
      target: ctx.source,
      backup: nil,
      deadline_ms: System.monotonic_time(:millisecond) + milliseconds
    }
  end

  defp permit(ctx), do: Disk.permit(ctx.pid, self(), :backup, ctx.source, ctx.source, nil)
  defp backup(ctx), do: Continuity.backup(ctx.store, ctx.source, permit(ctx), 5_000)

  defp publish(ctx) do
    assert {:ok, %{outcome: :stored, release: :confirmed, backup: backup}} = backup(ctx)
    backup
  end

  defp restore(ctx, backup, target \\ nil) do
    target = target || ctx.target
    grant = Disk.permit(ctx.pid, self(), :restore, ctx.source, target, backup)
    Continuity.restore(ctx.store, backup, target, grant, 5_000)
  end
end
