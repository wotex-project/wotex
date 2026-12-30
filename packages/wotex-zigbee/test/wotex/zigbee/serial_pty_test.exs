Code.require_file("../../support/reporting.exs", __DIR__)

defmodule Wotex.Zigbee.SerialPtyTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Zigbee

  alias Wotex.Zigbee.{
    Config,
    DataRequest,
    Error,
    Event,
    Firmware,
    Handle,
    Interview,
    Reply,
    Reporting,
    Routes,
    TestPtyUART
  }

  alias Wotex.Zigbee.Continuity.Profile
  alias Wotex.Zigbee.Interview.Result
  alias Wotex.Zigbee.Serial.CircuitsUART
  alias Wotex.Zigbee.ZCL.Configuration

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

  @tag qualification: "interview"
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

  test "the UART separates both ZCL directions, manufacturer, sequence and host identity" do
    {peer, handle, monitors, interview} = interview("interview_headers", [], 6)
    assert {:ok, empty} = Routes.new(handle.epoch)
    assert {:ok, routes} = Routes.adopt(empty, interview, now(), 5_000)
    assert {:ok, %{events: [_, _], dropped: 0}} = Zigbee.drain_events(handle, 6)

    for {endpoint, transaction, sequence, sender, receiver} <- [
          {3, 0x21, 0x3D, :client_to_server, :server_to_client},
          {5, 0x22, 0x3E, :server_to_client, :client_to_server}
        ] do
      record = %{id: 0x1234, report_direction: :receive}
      assert {:ok, request} = Configuration.read_reporting([record], sequence, sender, 0x1042)
      correlation = "read-#{endpoint}"

      assert {:ok, af} =
               DataRequest.new(
                 peer_ieee: @ieee,
                 route_address: 0x1234,
                 destination_endpoint: endpoint,
                 source_endpoint: 2,
                 cluster: 0,
                 transaction: transaction,
                 correlation_id: correlation,
                 data: request.payload
               )

      assert {:ok, %Reply{status: 0}} = Zigbee.send_routed_data(handle, routes, af, 1_000)

      assert {:ok,
              %{events: [reflected, other, stale, current, aps], dropped: 0, framing_faults: 0}} =
               Zigbee.drain_events(handle, 6)

      assert %Event{kind: :aps_confirm, transaction: ^transaction, status: 0} = aps

      for {wrong, direction, manufacturer, token} <- [
            {reflected, sender, 0x1042, sequence},
            {other, receiver, 0x1043, sequence},
            {stale, receiver, 0x1042, sequence - 1}
          ] do
        assert {:ok,
                %{
                  command: :read_reporting_response,
                  direction: ^direction,
                  manufacturer: ^manufacturer,
                  sequence: ^token
                }} = Configuration.decode_response(wrong.payload)

        assert {:error, %Error{kind: :invalid_value, operation: :zcl_configuration}} =
                 Configuration.observe(request, af, routes, wrong, now())
      end

      assert {:ok,
              %{
                outcome: :reported_success,
                issues: [],
                correlation_id: ^correlation,
                event: ^current,
                response: %{manufacturer: 0x1042, direction: ^receiver, sequence: ^sequence},
                records: [
                  %{
                    basis: :record,
                    request: ^record,
                    status: :success,
                    configuration: %{timeout_s: 60}
                  }
                ]
              }} =
               Configuration.observe(request, af, routes, current, now())
    end

    assert :ok = Zigbee.close(handle)
    released(peer, monitors)
  end

  @tag qualification: "reset"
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

  @tag qualification: "interview"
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

  @tag qualification: "negotiate"
  test "a one-byte version change closes the slave without a command" do
    peer = peer("drift")
    assert {:error, %Error{kind: :version_mismatch}} = Zigbee.open(config())
    expect_line(peer, "version")
    assert_receive {:opening, serial, uart}
    released(peer, monitors([serial, uart], [:normal, :noproc]))
  end

  @tag qualification: "negotiate"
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

  test "a new epoch reproduces only the same declared reporting cohort" do
    plan = reporting_plan()
    assert {:ok, sample} = observe("report_good", plan)

    assert %{
             reports: 4,
             repeated: 1,
             unrelated: 1,
             outside: 2,
             events: 8,
             within_limits: true,
             role: :mains,
             cohort_sha256: <<_::256>>
           } = sample

    assert sample.longest_gap_ms in 1..plan.duration_ms

    assert Enum.all?(Map.delete(sample, :cohort_sha256), fn {_, value} ->
             is_integer(value) or is_atom(value)
           end)

    assert {:ok, again} = observe("report_good", plan)
    assert again.cohort_sha256 == sample.cohort_sha256
    assert {:ok, other} = observe("report_good", %{plan | inventory_sha256: <<3::256>>})
    refute other.cohort_sha256 == sample.cohort_sha256
  end

  @tag qualification: "loss"
  test "sleepy samples retain gaps and do not infer fresh values from silence or duplicates" do
    plan = %{reporting_plan() | role: :sleepy, minimum_reports: 5}

    assert {:ok, %{reports: 4, repeated: 1, within_limits: false, role: :sleepy}} =
             observe("report_good", plan)

    assert {:ok, %{reports: 0, within_limits: false, longest_gap_ms: gap}} =
             observe("report_silent", plan)

    assert gap == plan.duration_ms

    assert {:ok, %{reports: 4, within_limits: false}} =
             observe("report_good", %{plan | minimum_reports: 1, max_gap_ms: 1})
  end

  @tag qualification: "loss"
  test "queue loss, malformed frames and inadmissible reports disqualify a busy stream" do
    assert {:ok, %{dropped: dropped, within_limits: false}} =
             observe("report_loss", reporting_plan())

    assert dropped >= 6

    # Resynchronization discards the entire 29-byte packet after the corrupt checksum.
    assert {:ok, %{rejected: 5, framing_faults: 29, reports: 4, within_limits: false}} =
             observe("report_invalid", reporting_plan())
  end

  test "bad plans, unpinned firmware, unexpected networks and client clusters fail closed" do
    plan = reporting_plan()
    peer = peer("owner_exit")
    assert {:ok, handle} = Zigbee.open(config())
    expect_line(peer, "version")
    assert_receive {:opening, serial, uart}
    monitors = monitors([handle.owner, serial, uart])

    for bad <- [
          Map.put(plan, :extra, true),
          %{plan | inventory_sha256: <<>>},
          %{plan | poll_ms: 0},
          %{plan | duration_ms: 10.0},
          %{plan | type: 0xFE},
          %{plan | batch: 1_025},
          %{plan | role: :unknown}
        ] do
      assert {:error, :invalid_plan} = Reporting.observe(handle, profile(), request(), bad)
    end

    assert {:error, :unverified_network} = Reporting.observe(handle, profile(), request(), plan)
    assert :ok = Zigbee.close(handle)
    released(peer, monitors)

    assert {:error, :unverified_network} =
             observe("report_network_drift", plan, %{profile() | channel: 16})

    assert {:error, :unverified_endpoint} =
             observe("report_client", %{plan | remote_endpoint: 5})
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

  @tag qualification: "loss"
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

  @tag qualification: "loss"
  test "abrupt coordinator exit interrupts an admitted request and retires the handle" do
    peer = peer("abrupt_exit")
    {handle, monitors} = open(peer)
    work = pending_request(peer, handle)
    assert Port.command(peer, "+")
    assert_receive {^peer, {:exit_status, 17}}, 3_000
    assert {:error, %Error{kind: :coordinator_lost}} = Task.await(work)
    assert_released(monitors)
    assert_lost(handle)
    refute_received {:opening, _, _}
  end

  @tag qualification: "loss"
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

  @tag qualification: "loss"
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

  test "selected reporting routes use the advertised server, type and manufacturer" do
    for {ep, profile, cluster, attribute, type, manufacturer} <- [
          {1, 260, 0x0702, 0, 0x25, nil},
          {12, 260, 0x0406, 0, 0x18, nil},
          {240, 0xFFFF, 0xFFFF, 0xFFFF, 0x31, 0},
          {8, 260, 0x0B04, 0x050B, 0x29, 0xFFFF},
          {2, 260, 0, 5, 0x42, nil},
          {5, 0, 0, 1, 0x10, 1}
        ] do
      plan = %{
        reporting_plan()
        | remote_endpoint: ep,
          profile_id: profile,
          cluster: cluster,
          attribute_id: attribute,
          type: type,
          manufacturer: manufacturer
      }

      assert {:ok, sample} = observe(report_route(plan), plan, profile(), :offsets)
      assert sample.within_limits and sample.reports == 4 and sample.repeated == 1
      assert sample.unrelated == 3 and sample.outside == 2 and sample.events == 10
      tag = if is_nil(manufacturer), do: <<0>>, else: <<1, manufacturer::little-16>>

      bytes =
        <<ep, profile::little-16, cluster::little-16, attribute::little-16, type, tag::binary>>

      assert sample.selector_sha256 == Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
    end
  end

  defp reporting_plan do
    %{
      role: :mains,
      inventory_sha256: <<2::256>>,
      duration_ms: 300,
      max_gap_ms: 300,
      minimum_reports: 4,
      poll_ms: 5,
      batch: 8,
      timeout_ms: 3_000,
      remote_endpoint: 3,
      profile_id: 0x0104,
      cluster: 0,
      attribute_id: 0,
      type: 0x20,
      manufacturer: nil
    }
  end

  defp request do
    {:ok, request} = Interview.new(peer_ieee: @ieee, route_address: 0x1234, source_endpoint: 2)
    request
  end

  defp profile do
    {:ok, profile} =
      Profile.new(
        family: :ti_cc26x2,
        chip_revision: "simulated",
        device_id: "pty-coordinator",
        version: {2, 0, 3, 2, 0},
        firmware_sha256: <<1::256>>,
        policy_sha256: <<2::256>>,
        coordinator_ieee: <<1, 2, 3, 4, 5, 6, 7, 8>>,
        extended_pan_id: <<0xA1, 0xA2, 0xA3, 0xA4, 0xA5, 0xA6, 0xA7, 0xA8>>,
        pan_id: 0x1234,
        channel: 15,
        network_key_sequence: 0
      )

    profile
  end

  @spec qualification_sample(map()) :: map()
  @spec qualification_sample(map(), 1 | 2) :: map()
  def qualification_sample(plan, version \\ 1) do
    :ets.new(TestPtyUART, [:named_table, :protected])
    scenario = if version == 2, do: report_route(plan), else: "report_good"
    assert {:ok, sample} = observe(scenario, plan, profile(), :offsets)
    sample
  end

  @spec exercise_reader(map(), function()) :: {:ok, map()} | {:error, atom()}
  def exercise_reader(plan, callback) when is_function(callback, 5) do
    :ets.new(TestPtyUART, [:named_table, :protected])
    observe(report_route(plan), plan, profile(), callback)
  end

  defp report_route(plan) do
    fields = ~w(remote_endpoint profile_id cluster attribute_id type manufacturer)a

    "report_route:" <>
      Enum.map_join(fields, ":", fn field ->
        case Map.fetch!(plan, field) do
          nil -> "-"
          number -> Integer.to_string(number)
        end
      end)
  end

  defp proof("report_route:" <> _, peer, {:ok, sample}) do
    assert_receive {^peer, {:data, {:eol, "selector " <> digest}}}, 3_000
    assert digest =~ ~r/\A[0-9a-f]{64}\z/
    {:ok, Map.put(sample, :selector_sha256, digest)}
  end

  defp proof(_, _, result), do: result

  defp observe(scenario, plan, profile \\ profile(), mode \\ :ordinary) do
    peer = peer(scenario)

    verifier =
      Task.async(fn ->
        assert_receive {:zigbee_firmware, challenge}, 3_000
        observation = %{device_id: "pty-coordinator", version: {2, 0, 3, 2, 0}, sha256: <<1::256>>}
        Firmware.reply(challenge, {:ok, observation})
      end)

    assert {:ok, pin} = Firmware.new(verifier.pid, <<1::256>>)
    capacity = if scenario == "report_loss", do: 8, else: 32
    assert {:ok, handle} = Zigbee.open(%{config() | firmware: pin, max_events: capacity})
    assert :ok = Task.await(verifier)
    expect_line(peer, "version")
    assert_receive {:opening, serial, uart}
    monitors = monitors([handle.owner, serial, uart])

    result =
      if scenario in ["report_network_drift", "report_client"] do
        Reporting.observe(handle, profile, request(), plan)
      else
        signal = {self(), make_ref()}
        reader = reader(mode)
        work = Task.async(fn -> reader.(handle, profile, request(), plan, signal) end)
        {_, ref} = signal
        assert_receive {:reporting_started, ^ref}, 3_000
        # Start strictly after the interview's final monotonic tick.
        Process.sleep(2)
        true = Port.command(peer, "+")
        Task.await(work, plan.duration_ms + plan.timeout_ms + 1_000)
      end

    assert :ok = Zigbee.close(handle)
    result = proof(scenario, peer, result)
    released(peer, monitors)
    result
  end

  defp reader(:offsets), do: &Reporting.observe_offsets/5
  defp reader(:ordinary), do: &Reporting.observe/5
  defp reader(callback) when is_function(callback, 5), do: callback

  defp interview(scenario, options, capacity \\ 2) do
    peer = peer(scenario)
    {handle, monitors} = open(peer, %{config() | max_events: capacity})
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

  defp open(peer, options \\ config()) do
    {handle, serial, uart} = started(peer, options)
    {handle, monitors([handle.owner, serial, uart])}
  end

  defp started(peer, options \\ config()) do
    verifier =
      Task.async(fn ->
        assert_receive {:zigbee_firmware, challenge}, 3_000

        Firmware.reply(
          challenge,
          {:ok, %{device_id: "pty-coordinator", version: {2, 0, 3, 2, 0}, sha256: <<1::256>>}}
        )
      end)

    {:ok, pin} = Firmware.new(verifier.pid, <<1::256>>)
    assert {:ok, %Handle{} = handle} = Zigbee.open(%{options | firmware: pin})
    assert :ok = Task.await(verifier)
    assert {:ok, %{sha256: <<1::256>>}} = Zigbee.firmware(handle)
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
    assert_released(monitors)
  end

  defp assert_released(monitors) do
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
