Code.require_file("../support/software/exposed_bridge.exs", __DIR__)

defmodule Wotex.Matter.ExposedBridgeConflictInteropTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Matter
  alias Wotex.Matter.{Address, AttributeReport, OnboardingMaterial, SoftwareExposedBridge}

  @moduletag :interop
  @moduletag :software
  @moduletag timeout: 120_000
  @light %{fabric_id: 55, node_id: 780_001, endpoint: 3, cluster: 6, member: 0}
  @empty %{tag: :anonymous, type: :structure, value: []}
  @second [fabric: 56, subject: 770_002]

  test "a competing fabric must refresh its write version and only approved changes reach reports" do
    fixture =
      System.fetch_env!("WOTEX_MATTER_EXPOSED_BRIDGE_FIXTURE")
      |> File.read!()
      |> Jason.decode!()

    root = SoftwareExposedBridge.prepare!(fixture, "conflict")
    on_exit(fn -> File.rm_rf!(root) end)

    {:ok, owner} =
      SoftwareExposedBridge.start_link(
        parent: self(),
        fixture: fixture,
        root: root,
        principals: [{55, 770_001, 780_001}, {56, 770_002, 780_002}]
      )

    on_exit(fn -> if Process.alive?(owner), do: GenServer.stop(owner) end)
    {:ok, session} = Matter.connect(SoftwareExposedBridge.controller_options(fixture, root))
    peer = {fixture, root}

    try do
      commission(session, peer)
      versions(session, peer)
      reports(session, peer, owner)

      assert {:ok, %{pending: 0, observations: 0, probing: false}} =
               SoftwareExposedBridge.call(owner, :status)

      refute_received {:bridge_lost, _, _, _}
    after
      assert :ok = Matter.disconnect(session)
      assert :ok = SoftwareExposedBridge.call(owner, :close)
    end
  end

  defp commission(session, peer) do
    assert {:ok, %{case: :established}} =
             Matter.commission_on_network(session, %{
               node_id: 780_001,
               setup_pin: 20_202_021,
               discriminator: 3840,
               timeout: 15_000
             })

    assert {:ok, %OnboardingMaterial{} = material} =
             Matter.open_commissioning_window(session, %{
               node_id: 780_001,
               timeout_s: 180,
               iteration_count: 10_000,
               discriminator: 3840
             })

    {output, status} = run(peer, ["pairing", "code", "780002", material.manual_code])
    assert status == 0
    assert String.contains?(output, "Commissioning complete for node ID")
  end

  defp versions(session, peer) do
    # Two controllers share the cluster but never share credentials. Read
    # through the first controller and use the exact returned version on the second.
    before_change = read_version(session, false)
    assert {:ok, %{status: 0}} = Matter.invoke_command(session, %{@light | member: 1}, @empty)
    assert_approved(55, 1)
    current = read_version(session, true)
    assert before_change != current
    stale_write(peer, before_change)

    {_, status} = write(peer, 2, current)
    assert status == 0

    assert_receive {:bridge_policy, %{operation: :write, data_version: ^current} = request,
                    context},
                   1000

    assert request.path == %{endpoint: 3, cluster: 6, member: 0x4003}
    assert request.fabric_scope.fabric_id == 56
    assert request.principal.subject == 770_002
    assert request.payload == {:nullable_enum8, 2}
    assert_receive {:bridge_handler, _, :writeproperty, "startup", ^context}, 1000

    after_change = read_version(session, true)
    assert after_change != current
    stale_write(peer, current)
    {output, status} = run(peer, ["onoff", "read", "start-up-on-off", "780002", "3"])
    assert status == 0
    assert output =~ "StartUpOnOff: 2"
    assert read_version(session, true) == after_change
  end

  defp stale_write(peer, version) do
    {output, status} = write(peer, 1, version)
    assert status != 0
    assert output =~ "0x92"
    refute_received {:bridge_policy, %{operation: :write}, _}
    refute_received {:bridge_handler, _, :writeproperty, _, _}
  end

  defp write(peer, value, version) do
    run(peer, [
      "onoff",
      "write",
      "start-up-on-off",
      Integer.to_string(value),
      "780002",
      "3",
      "--data-version",
      Integer.to_string(version)
    ])
  end

  defp reports(session, peer, owner) do
    assert {:ok, subscription} =
             Matter.subscribe(session, %{
               kind: :attribute,
               paths: [@light],
               min_interval_s: 0,
               max_interval_s: 10,
               resubscribe: false
             })

    reference = subscription.reference
    original = report(reference, true, true)
    assert :ok = SoftwareExposedBridge.call(owner, {:deny_fabric, 56})
    {output, status} = run(peer, ["onoff", "off", "780002", "3"])
    assert status != 0
    assert output =~ "0x7e"

    assert_receive {:bridge_policy, %{operation: :invoke, fabric_scope: %{fabric_id: 56}}, _}, 1000
    refute_received {:bridge_handler, _, :invokeaction, _, _}
    assert read_version(session, true) == original.data_version
    refute_received {:wotex_matter, ^reference, _}

    assert :ok = SoftwareExposedBridge.call(owner, {:allow_fabric, 56})
    assert {_, 0} = run(peer, ["onoff", "off", "780002", "3"])
    assert_approved(56, 0)
    changed = report(reference, false, false)
    assert changed.sdk_subscription_id == original.sdk_subscription_id
    assert changed.report_id > original.report_id
    assert changed.data_version != original.data_version
    assert read_version(session, false) == changed.data_version

    assert :ok = Matter.unsubscribe(session, subscription)
    assert {_, 0} = run(peer, ["onoff", "on", "780002", "3"])
    assert_approved(56, 1)
    assert read_version(session, true) != changed.data_version
    refute_receive {:wotex_matter, ^reference, _}, 1100
  end

  defp read_version(session, value) do
    assert {:ok, %AttributeReport{value: %{type: :boolean, value: ^value}, data_version: version}} =
             Matter.read_attribute(session, @light)

    assert version in 0..0xFFFFFFFF
    version
  end

  defp report(reference, value, initial) do
    expected = %{tag: :anonymous, type: :boolean, value: value}
    assert_receive {:wotex_matter, ^reference, {:ok, ^expected, metadata}}, 5000
    assert metadata.kind == :attribute
    assert {:ok, metadata.path} == Address.new(@light)
    assert metadata.initial == initial
    assert metadata.data_version in 0..0xFFFFFFFF
    metadata
  end

  defp assert_approved(fabric, member) do
    assert_receive {:bridge_policy, %{operation: :invoke} = request, context}, 1000
    assert request.principal.auth_mode == :case
    assert request.fabric_scope.fabric_id == fabric
    assert request.path == %{endpoint: 3, cluster: 6, member: member}
    assert_receive {:bridge_handler, _, :invokeaction, "set", ^context}, 1000
    id = context.request_id
    assert_receive {:bridge_approved, ^id, {:ok, :applied}}, 1000
  end

  defp run({fixture, root}, args), do: SoftwareExposedBridge.peer(fixture, root, args, @second)
end
