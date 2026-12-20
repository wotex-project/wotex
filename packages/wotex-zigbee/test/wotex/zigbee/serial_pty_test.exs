defmodule Wotex.Zigbee.SerialPtyTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Zigbee
  alias Wotex.Zigbee.{Config, Error, Event, Firmware, Handle, Interview, Reply, Routes, TestPtyUART}
  alias Wotex.Zigbee.Interview.Result
  alias Wotex.Zigbee.Serial.CircuitsUART

  @ieee <<8, 7, 6, 5, 4, 3, 2, 1>>
  @peer Path.expand("../../support/znp_pty.py", __DIR__)

  setup do
    :ets.new(TestPtyUART, [:named_table, :protected])
    :ok
  end

  test "a real UART carries version and reordered indications with bounded loss before SRSP" do
    peer = peer("reorder")
    {handle, monitors} = open(peer)
    work = Task.async(fn -> Zigbee.active_endpoints(handle, 0x1234, 3_000) end)
    expect_line(peer, "active_ep")
    assert {:error, %Error{kind: :overload}} = Zigbee.active_endpoints(handle, 0x5678, 1_000)
    assert Port.command(peer, "+")
    assert {:ok, %Reply{subsystem: 5, id: 5, status: 0}} = Task.await(work)

    assert {:ok, %{events: [first, second], dropped: 1, framing_faults: 8}} =
             Zigbee.drain_events(handle, 2)

    assert %Event{
             kind: :zdo_active_endpoints,
             status: 0,
             source_address: 0x1234,
             zdo: %{network_address: 0x1234, endpoints: [1, 240]}
           } = first

    assert %Event{
             kind: :zdo_active_endpoints,
             status: 0x84,
             source_address: 0x5678,
             zdo: %{network_address: 0x5678, endpoints: []}
           } = second

    assert {:ok, %{events: [], dropped: 0, framing_faults: 0}} = Zigbee.drain_events(handle, 1)
    assert :ok = Zigbee.close(handle)
    released(peer, monitors)
  end

  test "an independent peer checks discovery and both Basic reads through the real UART" do
    {peer, handle, monitors, result} = interview("interview", [])
    assert %Result{outcome: :complete, identity_matches: true, owner_epoch: epoch} = result
    assert epoch == handle.epoch
    assert [_, _, active, _, other, client, _, first, second] = result.steps
    assert active.response.zdo.endpoints == [3, 4, 5, 11]
    assert other.response.zdo.descriptor.profile == 0xFFFF
    assert client.response.zdo.descriptor.output_clusters == [0]
    assert client.response.zdo.descriptor.input_clusters == []

    for {step, endpoint, token, secured} <- [{first, 3, 0, false}, {second, 11, 1, true}] do
      assert step.stage == {:basic, endpoint}
      assert %Reply{status: 0} = step.admission
      assert %Event{kind: :aps_confirm, transaction: ^token, status: 0} = step.confirmation
      assert step.response.security_used == secured
      assert step.response.transaction == 0x78
      assert step.attributes.sequence == token

      assert Enum.map(step.attributes.attributes, &{&1.id, &1.value}) ==
               [{0xFFFD, 3}, {5, "lux"}, {0, 8}, {4, "demo"}]
    end

    assert {:ok, %{events: [report, stale], dropped: 0, framing_faults: 0}} =
             Zigbee.drain_events(handle, 2)

    assert %Event{source_endpoint: 3, security_used: false, payload: <<8, 25, 10, 0, 0, 32, 8>>} =
             report

    assert %Event{source_endpoint: 11, security_used: false, payload: <<8, 0, 1, _::binary>>} =
             stale

    now = System.monotonic_time(:millisecond)
    assert {:ok, empty} = Routes.new(epoch)
    assert {:ok, routes} = Routes.adopt(empty, result, now, 5_000)

    assert {:ok, %{entry: %{peer_ieee: @ieee}, event: ^report}} =
             Routes.resolve(routes, report, now)

    assert :ok = Zigbee.close(handle)
    released(peer, monitors)
  end

  test "reset on a live UART fences the reply and requires new route evidence" do
    {peer, old, monitors, first} = interview("interview_reset", [])
    assert {:ok, routes} = Routes.new(old.epoch)
    assert {:ok, routes} = Routes.adopt(routes, first, now(), 5_000)
    assert {:ok, %{events: [report, _]}} = Zigbee.drain_events(old, 2)
    assert {:ok, %{event: ^report}} = Routes.resolve(routes, report, now())

    assert {:error, %Error{kind: :coordinator_lost, operation: :command}} =
             Zigbee.active_endpoints(old, 0x1234, 3_000)

    released(peer, monitors)
    assert_lost(old)
    {next, fresh, monitors, second} = interview("interview", [])
    refute fresh.epoch == old.epoch
    assert {:ok, routes} = Routes.rebind(routes, fresh.epoch)
    assert {:error, %Error{kind: :stale_epoch}, ^routes} = Routes.adopt(routes, first, now(), 5_000)
    assert {:ok, %{events: [current, _]}} = Zigbee.drain_events(fresh, 2)
    assert {:error, %Error{kind: :stale_epoch}} = Routes.resolve(routes, current, now())
    assert {:ok, routes} = Routes.adopt(routes, second, now(), 5_000)
    assert {:error, %Error{kind: :stale_epoch}} = Routes.resolve(routes, report, now())

    assert {:ok, %{event: ^current, entry: %{peer_ieee: @ieee}}} =
             Routes.resolve(routes, current, now())

    assert :ok = Zigbee.close(fresh)
    released(next, monitors)
  end

  test "a selected Basic read keeps the peer's per-record status and refuses adoption" do
    {peer, handle, monitors, result} = interview("interview_subset", basic_attributes: [5, 4])
    assert %Result{outcome: :partial, identity_matches: true} = result
    assert [_, _, _, _, %{stage: {:basic, 3}, issues: [:attribute_failure]} = last] = result.steps

    assert [%{id: 5, value: "lux"}, %{id: 4, status: {:error, 0x86}, value: nil}] =
             last.attributes.attributes

    reject_route(handle, result)
    assert :ok = Zigbee.close(handle)
    released(peer, monitors)
  end

  test "an identity mismatch or a restricted endpoint ends inspection without another write" do
    for {scenario, options, stage, issue} <- [
          {"interview_mismatch", [peer_ieee: <<1::64>>], :identity, :identity_mismatch},
          {"interview_restricted", [], :active, :unsupported_endpoint}
        ] do
      {peer, handle, monitors, result} = interview(scenario, options)
      assert %Result{outcome: :partial} = result
      assert result.identity_matches == (stage == :active)
      assert %{stage: ^stage, issues: [^issue]} = List.last(result.steps)
      reject_route(handle, result)
      assert :ok = Zigbee.close(handle)
      released(peer, monitors)
    end
  end

  test "a one-byte version change closes the slave without a command" do
    peer = peer("drift")
    assert {:error, %Error{kind: :version_mismatch}} = Zigbee.open(config())
    expect_line(peer, "version")
    assert_receive {:opening, serial, uart}
    released(peer, monitors([serial, uart], [:normal, :noproc]))
  end

  test "matching version on a reopened UART cannot substitute for the pinned image" do
    for digest <- [<<1::256>>, <<2::256>>] do
      peer = peer("owner_exit")

      verifier =
        Task.async(fn ->
          assert_receive {:zigbee_firmware, challenge}, 3_000
          assert %{device_id: "pty-coordinator", version: {2, 0, 3, 2, 0}} = challenge
          refute Map.has_key?(challenge, :sha256)
          observation = %{device_id: "pty-coordinator", version: {2, 0, 3, 2, 0}, sha256: digest}
          assert :ok = Firmware.reply(challenge, {:ok, observation})
          challenge.owner_epoch
        end)

      {:ok, pin} = Firmware.new(verifier.pid, <<1::256>>)
      result = Zigbee.open(%{config() | firmware: pin})
      epoch = Task.await(verifier)
      expect_line(peer, "version")
      assert_receive {:opening, serial, uart}

      if digest == <<1::256>> do
        assert {:ok, handle} = result
        assert {:ok, %{owner_epoch: ^epoch, sha256: ^digest}} = Zigbee.firmware(handle)
        assert :ok = Zigbee.close(handle)
      else
        assert {:error, %Error{kind: :firmware_mismatch}} = result
      end

      released(peer, monitors([serial, uart], [:normal, :noproc]))
    end
  end

  test "a missing or mismatched response closes the epoch and never resends" do
    for {scenario, kind} <- [{"silence", :timeout}, {"wrong_reply", :invalid_frame}] do
      peer = peer(scenario)
      {handle, monitors} = open(peer)
      assert {:error, %Error{kind: ^kind}} = Zigbee.active_endpoints(handle, 0x1234, 350)
      expect_line(peer, "active_ep")
      released(peer, monitors)
      assert_lost(handle)
    end
  end

  test "master hangup during a request requires a new negotiation and rejects the old handle" do
    peer = peer("disconnect")
    {old, monitors} = open(peer)
    work = pending_request(peer, old)
    assert Port.command(peer, "+")
    assert {:error, %Error{kind: :coordinator_lost}} = Task.await(work)
    released(peer, monitors, "hangup")

    next = peer("owner_exit")
    {fresh, monitors} = open(next)
    refute old.epoch == fresh.epoch
    assert_lost(old)
    assert {:ok, %{events: []}} = Zigbee.drain_events(fresh, 1)
    assert :ok = Zigbee.close(fresh)
    released(next, monitors)
  end

  test "abrupt owner death also releases the private UART and slave" do
    peer = peer("owner_exit")
    {handle, monitors} = open(peer)
    owner = handle.owner
    previous = Process.flag(:trap_exit, true)

    try do
      Process.exit(owner, :kill)
      assert_receive {:EXIT, ^owner, :killed}, 3_000
    after
      Process.flag(:trap_exit, previous)
    end

    {ref, _} = Map.fetch!(monitors, owner)
    released(peer, Map.put(monitors, owner, {ref, [:killed]}))
    assert_lost(handle)
  end

  test "loss of the unlinked serial adapter retires an idle owner" do
    peer = peer("owner_exit")
    {handle, serial, uart} = started(peer)
    owner = handle.owner
    ref = Process.monitor(owner)
    refs = monitors([serial, uart], [:killed])
    Process.exit(serial, :kill)
    released(peer, refs)
    assert_receive {:DOWN, ^ref, :process, ^owner, :normal}, 1_000
    assert_lost(handle)
  end

  test "loss of the unlinked serial adapter interrupts a pending request" do
    peer = peer("silence")
    {handle, serial, uart} = started(peer)
    owner = handle.owner
    ref = Process.monitor(owner)
    refs = monitors([serial, uart], [:killed])
    work = pending_request(peer, handle)
    Process.exit(serial, :kill)
    released(peer, refs)
    assert {:ok, {:error, %Error{kind: :coordinator_lost}}} = Task.yield(work, 1_000)
    assert_receive {:DOWN, ^ref, :process, ^owner, :normal}, 1_000
    assert_lost(handle)
  end

  defp interview(scenario, options) do
    peer = peer(scenario)
    {handle, monitors} = open(peer)
    defaults = [peer_ieee: @ieee, route_address: 0x1234, source_endpoint: 2]
    assert {:ok, request} = Interview.new(Keyword.merge(defaults, options))
    assert {:ok, result} = Zigbee.interview(handle, request, 3_000)
    expect_line(peer, "interviewed")
    {peer, handle, monitors, result}
  end

  defp now, do: System.monotonic_time(:millisecond)

  defp reject_route(handle, result) do
    assert {:ok, empty} = Routes.new(handle.epoch)
    now = System.monotonic_time(:millisecond)
    assert {:error, %Error{kind: :invalid_value}, ^empty} = Routes.adopt(empty, result, now, 5_000)
  end

  defp pending_request(peer, handle) do
    work = Task.async(fn -> Zigbee.active_endpoints(handle, 0x1234, 3_000) end)
    expect_line(peer, "active_ep")
    # The peer can read bytes before the driver's write returns. Wait until
    # the owner has admitted the first request before removing the adapter.
    assert {:error, %Error{kind: :overload}} = Zigbee.active_endpoints(handle, 0x5678, 1_000)
    work
  end

  defp peer(scenario) do
    python = System.find_executable("python3") || flunk("The isolated PTY peer needs Python 3")

    port =
      Port.open(
        {:spawn_executable, python},
        [
          :binary,
          :exit_status,
          :use_stdio,
          :stderr_to_stdout,
          {:line, 200},
          args: ["-I", "-u", @peer, scenario]
        ]
      )

    assert_receive {^port, {:data, {:eol, path}}}, 3_000
    assert path =~ ~r/\A\/dev\/(?:ttys|pts\/)[0-9]+\z/
    true = :ets.insert(TestPtyUART, {:device, path, self()})
    port
  end

  defp config do
    {:ok, config} =
      Config.new(
        serial: CircuitsUART,
        serial_options: [vendor_id: 1, product_id: 2, uart_module: TestPtyUART],
        device_id: "pty-coordinator",
        expected_version: {2, 0, 3, 2, 0},
        max_events: 2,
        timeout_ms: 3_000
      )

    config
  end

  defp open(peer) do
    {handle, serial, uart} = started(peer)
    {handle, monitors([handle.owner, serial, uart])}
  end

  defp started(peer) do
    assert {:ok, %Handle{} = handle} = Zigbee.open(config())
    expect_line(peer, "version")
    assert_receive {:opening, serial, uart}
    {handle, serial, uart}
  end

  defp monitors(pids, allowed \\ [:normal]) do
    Map.new(pids, fn pid -> {pid, {Process.monitor(pid), allowed}} end)
  end

  defp expect_line(peer, expected) do
    assert_receive {^peer, {:data, {:eol, line}}}, 3_000
    assert line == expected
  end

  defp released(peer, monitors, notice \\ "released") do
    expect_line(peer, notice)
    assert_receive {^peer, {:exit_status, 0}}, 3_000

    for {pid, {ref, allowed}} <- monitors do
      assert_receive {:DOWN, ^ref, :process, ^pid, reason}, 3_000
      assert reason in allowed
    end
  end

  defp assert_lost(handle) do
    assert {:error, %Error{kind: :coordinator_lost}} =
             Zigbee.active_endpoints(handle, 0x1234, 1_000)

    assert {:error, %Error{kind: :coordinator_lost}} = Zigbee.drain_events(handle, 1)
  end
end
