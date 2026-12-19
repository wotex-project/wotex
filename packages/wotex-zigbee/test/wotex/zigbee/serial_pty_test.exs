defmodule Wotex.Zigbee.SerialPtyTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Zigbee
  alias Wotex.Zigbee.{Config, Error, Event, Handle, Reply, TestPtyUART}
  alias Wotex.Zigbee.Serial.CircuitsUART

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

  test "a one-byte version change closes the slave without a command" do
    peer = peer("drift")
    assert {:error, %Error{kind: :version_mismatch}} = Zigbee.open(config())
    expect_line(peer, "version")
    assert_receive {:opening, serial, uart}
    released(peer, monitors([serial, uart], [:normal, :noproc]))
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
