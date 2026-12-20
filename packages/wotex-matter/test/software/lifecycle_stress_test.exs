Code.require_file("../support/software/controller_port.exs", __DIR__)
Code.require_file("../support/software/resources.exs", __DIR__)

defmodule Wotex.Matter.NativeLifecycleStressTest do
  @moduledoc false

  use ExUnit.Case, async: false
  alias Wotex.Matter
  alias Wotex.Matter.{AttributeReport, Native, SoftwareControllerPort, SoftwareResources}

  @moduletag :software
  @moduletag :interop
  @moduletag timeout: 300_000

  test "real peer reads, concurrent callers and repeated native ownership return resources" do
    fixture =
      System.fetch_env!("WOTEX_MATTER_NATIVE_STRESS_FIXTURE")
      |> File.read!()
      |> Jason.decode!()

    controller = fixture["controller"]

    options =
      [
        client: Native,
        listen_port: 5702,
        lifecycle: :persistent,
        storage_mode: :open_existing,
        authority: :stored,
        timeout: 10_000
      ] ++
        Enum.map(
          [
            :executable,
            :executable_sha256,
            :storage_path,
            :vendor_id,
            :fabric_id,
            :controller_node_id,
            :paa_trust_store
          ],
          &{&1, Map.fetch!(controller, Atom.to_string(&1))}
        )

    node = %{fabric_id: options[:fabric_id], node_id: Map.fetch!(fixture, "node_id")}

    address =
      connected(fixture, options, fn session, _, _ ->
        assert {:ok, catalogue} = Matter.discover_endpoints(session, node)

        [endpoint | _] =
          catalogue.endpoints
          |> Enum.filter(fn entry ->
            match?({:ok, _}, entry.server_clusters) and
              6 in elem(entry.server_clusters, 1).value
          end)
          |> Enum.sort_by(& &1.endpoint)

        Map.merge(node, %{endpoint: endpoint.endpoint, cluster: 6, member: 0})
      end)

    baseline_ports = MapSet.new(Port.list())

    samples =
      connected(fixture, options, fn session, child, probe ->
        value = read(session, address)
        baseline_native = SoftwareResources.quiescent!(probe)
        baseline_fds = fd_count(child)
        baseline_monitors = monitors(session.handle.pid)

        samples =
          for count <- 1..10 do
            for _ <- 1..100, do: assert(read(session, address) == value)
            native = SoftwareResources.quiescent!(probe, baseline_native)
            assert fd_count(child) == baseline_fds
            assert monitors(session.handle.pid) == baseline_monitors
            assert admission_drained?(session.handle)

            %{
              completed_reads: count * 100,
              rss_kib: rss(child),
              fds: fd_count(child),
              native: native
            }
          end

        results =
          1..32
          |> Task.async_stream(fn _ -> read(session, address) end,
            max_concurrency: 32,
            ordered: false,
            timeout: 15_000
          )
          |> Enum.to_list()

        assert length(results) == 32
        assert Enum.all?(results, &(&1 == {:ok, value}))
        SoftwareResources.quiescent!(probe, baseline_native)
        assert fd_count(child) == baseline_fds
        assert admission_drained?(session.handle)

        for cycle <- 1..100 do
          parent = self()

          receiver =
            spawn(fn ->
              receive do
                {:wotex_matter, _, {:ok, _, _}} -> send(parent, {:initial, self()})
              end

              Process.sleep(:infinity)
            end)

          monitor = Process.monitor(receiver)

          try do
            assert {:ok, subscription} =
                     Matter.subscribe(session, %{
                       kind: :attribute,
                       paths: [address],
                       receiver: receiver,
                       min_interval_s: 0,
                       max_interval_s: 1,
                       resubscribe: false
                     })

            stream_owner =
              :sys.get_state(session.handle.pid).subscriptions[subscription.reference].stream_owner

            assert is_pid(stream_owner) and stream_owner != session.handle.pid
            stream_monitor = Process.monitor(stream_owner)
            assert_receive {:initial, ^receiver}, 3_000
            Process.exit(receiver, :kill)
            assert_receive {:DOWN, ^monitor, :process, ^receiver, :killed}, 1_000
            assert drained?(session.handle.pid, 100)
            assert_receive {:DOWN, ^stream_monitor, :process, ^stream_owner, _}, 1_000
            refute Process.alive?(stream_owner)
            assert monitors(session.handle.pid) == baseline_monitors
            assert read(session, address) == value
            native = SoftwareResources.quiescent!(probe, baseline_native)
            assert native["objects"]["subscription"]["acquired"] == cycle
            assert fd_count(child) == baseline_fds
            # Allow the software server to observe cancellation of its old client.
            Process.sleep(1050)
          after
            Process.exit(receiver, :kill)
            Process.demonitor(monitor, [:flush])
          end
        end

        samples
      end)

    assert MapSet.new(Port.list()) == baseline_ports

    open_close = Map.fetch!(fixture, "open_close")
    open_close_controller = Map.fetch!(open_close, "controller")

    open_close_options =
      [
        client: Native,
        listen_port: 5702,
        lifecycle: :persistent,
        storage_mode: :open_existing,
        authority: :stored,
        timeout: 10_000
      ] ++
        Enum.map(
          [
            :executable,
            :executable_sha256,
            :storage_path,
            :vendor_id,
            :fabric_id,
            :controller_node_id,
            :paa_trust_store
          ],
          &{&1, Map.fetch!(open_close_controller, Atom.to_string(&1))}
        )

    open_close_address = %{
      fabric_id: open_close_options[:fabric_id],
      node_id: Map.fetch!(open_close, "node_id"),
      endpoint: 1,
      cluster: 6,
      member: 0
    }

    for _ <- 1..100 do
      connected(open_close, open_close_options, fn session, _, probe ->
        value = read(session, open_close_address)
        SoftwareResources.quiescent!(probe)
        value
      end)

      assert MapSet.new(Port.list()) == baseline_ports
    end

    File.write!(
      fixture["result_path"],
      Jason.encode!(%{
        status: "passed",
        sequential_reads: 1000,
        concurrent_callers: 32,
        receiver_death_cycles: 100,
        open_close_cycles: 100,
        native_generations_observed: 102,
        rss_samples: samples,
        endpoint: address.endpoint,
        owned_ports_after_cleanup: 0
      }),
      [:exclusive]
    )
  end

  defp connected(fixture, options, function) do
    SoftwareResources.with_probe(fixture["resource_directory"], fn probe ->
      listen_port = Keyword.fetch!(options, :listen_port)
      SoftwareControllerPort.available!(listen_port)
      assert {:ok, session} = Matter.connect(options)
      owner = session.handle.pid
      monitor = Process.monitor(owner)
      {:links, links} = Process.info(owner, :links)
      [port] = Enum.filter(links, &is_port/1)
      {:os_pid, child} = Port.info(port, :os_pid)

      try do
        SoftwareControllerPort.bound!(listen_port, child)
        result = function.(session, child, probe)
        assert :ok = Matter.disconnect(session)
        assert_receive {:DOWN, ^monitor, :process, ^owner, :normal}, 1000
        assert child_stopped?(child, 100)
        SoftwareControllerPort.available!(listen_port)
        assert :ets.info(session.handle.admission) == :undefined
        SoftwareResources.final!(probe)
        result
      after
        if Process.alive?(owner), do: Matter.disconnect(session)
      end
    end)
  end

  defp read(session, address) do
    assert {:ok, %AttributeReport{value: %{type: :boolean} = value}} =
             Matter.read_attribute(session, address)

    value
  end

  defp drained?(_, 0), do: false

  defp drained?(owner, remaining) do
    state = :sys.get_state(owner, 1000)

    if Enum.all?(
         [
           :subscriptions,
           :subscription_ids,
           :subscription_monitors,
           :internal_requests,
           :cancellation_deadlines
         ],
         &(Map.fetch!(state, &1) == %{})
       ) and state.report_ledger.pending == %{} and state.report_ledger.streams == %{} do
      true
    else
      Process.sleep(10)
      drained?(owner, remaining - 1)
    end
  end

  defp child_stopped?(_, 0), do: false

  defp child_stopped?(pid, remaining) do
    case Wotex.Matter.Native.ProcessCommand.run("kill", ["-0", Integer.to_string(pid)],
           stderr_to_stdout: true
         ) do
      {_, 0} ->
        Process.sleep(10)
        child_stopped?(pid, remaining - 1)

      {_, _} ->
        true
    end
  end

  defp monitors(owner) do
    {:monitors, values} = Process.info(owner, :monitors)
    MapSet.new(values)
  end

  defp admission_drained?(handle) do
    state = :sys.get_state(handle.pid)

    :ets.info(handle.admission, :size) == 1 and state.calls == %{} and
      state.caller_monitors == %{} and :queue.is_empty(state.call_order) and
      state.active_call == nil
  end

  defp fd_count(pid),
    do:
      "/proc/#{pid}/fd"
      |> File.ls!()
      |> length()

  defp rss(pid) do
    [_, value] = Regex.run(~r/^VmRSS:\s+(\d+)\s+kB$/m, File.read!("/proc/#{pid}/status"))
    String.to_integer(value)
  end
end
