Code.require_file("fabric_trace.exs", __DIR__)

defmodule InstalledBridge.FabricsTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias InstalledBridge.{FabricTrace, Peer, Records}
  alias Wotex.Matter.Native.ProcessCommand
  alias Wotex.Matter.SoftwareExposedBridge, as: Bridge

  @tag timeout: 190_000
  test "an explicitly selected installed sequence has matching client and bridge observations" do
    id = Application.fetch_env!(:installed_bridge, :case_id)
    fixture = JSON.decode!(File.read!("/run/bridge/fixture.json"))
    root = Bridge.prepare!(fixture, "fabrics")

    on_exit(fn ->
      File.rm_rf!(root)
      File.rm_rf!("/run/controllers")
      File.rm_rf!("/run/window.json")
    end)

    File.mkdir!("/run/controllers")
    File.chmod!("/run/controllers", 0o700)

    try do
      state = %{
        case: id,
        root: root,
        fixture: fixture,
        generation: 1,
        versions: %{},
        ports: %{},
        epochs: %{},
        deadline: now() + 180_000,
        trace: nil,
        interrupted: false
      }

      state = start_bridge(state)
      final = Records.plan!(id) |> Enum.with_index(1) |> Enum.reduce(state, &step/2)
      assert final.ports == %{}
      assert now() <= final.deadline
      :ok = Bridge.call(final.owner, :close)
      :ok = FabricTrace.finish!(final.trace)
      assert no_controller_sockets?()
    after
      Enum.each(Process.get(:ports, []), fn port -> if Port.info(port), do: Port.close(port) end)
      owner = Process.get(:current_bridge)
      if owner && Process.alive?(owner), do: GenServer.stop(owner, :normal, 5_000)
    end
  end

  defp no_controller_sockets? do
    for table <- ~w(udp udp6),
        line <- File.stream!("/proc/net/" <> table),
        [_index, local | _] = String.split(line),
        reduce: true do
      clean -> clean and not String.ends_with?(local, [":170F", ":1710"])
    end
  end

  defp start_bridge(s) do
    {:ok, owner} =
      Bridge.start_link(
        parent: self(),
        fixture: s.fixture,
        root: s.root,
        principals: FabricTrace.principals()
      )

    Process.put(:current_bridge, owner)
    {:ok, %{generation: generation}} = Bridge.call(owner, :status)
    Map.merge(s, %{owner: owner, trace: FabricTrace.open!(s.trace, generation)})
  end

  defp step({["host", "malformed"], index}, s) do
    port = Map.fetch!(s.ports, "b")

    ticket = %{
      "case" => s.case,
      "controller" => "b",
      "generation" => s.generation,
      "ordinal" => index,
      "step" => "malformed"
    }

    true = Port.command(port, [JSON.encode!(ticket), 10])
    assert_receive {^port, {:data, {:eol, "{}" = line}}}, 2_000
    assert_raise MatchError, fn -> Records.accept!(line, ticket, ["b", "malformed", 0, []], %{}) end
    s
  end

  defp step({["host", command], _}, s), do: control(command, s)

  defp step({[who, name | _] = row, index}, s) do
    s = if name in ~w(pair resume), do: start_peer(s, who), else: s
    port = Map.fetch!(s.ports, who)

    ticket = %{
      "case" => s.case,
      "controller" => who,
      "generation" => Map.fetch!(s.epochs, who),
      "ordinal" => index,
      "step" => name
    }

    version =
      case name do
        "fresh" -> Map.fetch!(s.versions, "latest")
        "stale" -> Map.fetch!(s.versions, "previous")
        _ -> nil
      end

    command = JSON.encode!(%{step: name, ordinal: index, version: version})
    until = min(s.deadline, now() + 30_000)
    true = Port.command(port, [command, 10])
    s = if name == "interrupted", do: interrupt(s), else: s

    line =
      receive do
        {^port, {:data, {:eol, line}}} -> line
        {unexpected, _} when is_port(unexpected) -> flunk("unexpected controller output")
      after
        remaining(until) -> flunk("controller deadline")
      end

    versions = Records.accept!(line, ticket, row, s.versions)
    trace = FabricTrace.step!(s.trace, who, name, version)
    s = %{s | versions: versions, trace: trace}
    assert now() <= until

    if name == "close" do
      assert_receive {^port, {:exit_status, 0}}, remaining(until)
      refute_received {^port, _}
      %{s | ports: Map.delete(s.ports, who)}
    else
      s
    end
  end

  defp start_peer(s, who) do
    refute Map.has_key?(s.ports, who)
    port = Peer.start!(s.case, who, s.generation, s.trace.stores[who])
    Process.put(:ports, [port | Process.get(:ports, [])])
    %{s | ports: Map.put(s.ports, who, port), epochs: Map.put(s.epochs, who, s.generation)}
  end

  defp control("reopen", s) do
    assert s.ports == %{}
    if s.interrupted, do: GenServer.stop(s.owner), else: :ok = Bridge.call(s.owner, :close)
    Bridge.reopen!(s.root)
    start_bridge(%{s | generation: s.generation + 1, interrupted: false, versions: %{}})
  end

  defp control("replace", s) do
    refute Map.has_key?(s.ports, "b")
    %{s | trace: FabricTrace.replace!(s.trace), generation: s.generation + 1}
  end

  defp control(command, s) when command in ~w(pin repin) do
    :ok = Bridge.call(s.owner, {:pin_principal, Map.fetch!(s.trace.last, "b")})
    s
  end

  defp control("idle-loss", s), do: kill_owned(s, :none)

  defp control(command, s) when command in ~w(feedback-on feedback-off) do
    sample = %{
      thing: <<0, 1>>,
      endpoint: 3,
      reachable: true,
      on_off: command == "feedback-on",
      temperature: nil
    }

    assert {:ok, :applied} = Bridge.call(s.owner, {:observe, sample})
    s
  end

  defp control(command, s) do
    action =
      case command do
        "interrupt" -> {:delay, 1_000}
        "deny" -> {:deny_fabric, 56}
        "allow" -> {:allow_fabric, 56}
      end

    :ok = Bridge.call(s.owner, action)
    s
  end

  defp interrupt(s) do
    {trace, worker} = FabricTrace.interrupt!(s.trace)
    monitor = Process.monitor(worker)
    s = kill_owned(%{s | trace: trace}, :unknown)
    assert_receive {:DOWN, ^monitor, :process, ^worker, _}, 2_000
    s
  end

  defp kill_owned(s, effect) do
    generation = s.trace.generation
    connection = Bridge.call(s.owner, :connection)
    {:links, links} = Process.info(connection, :links)
    [port] = Enum.filter(links, &is_port/1)
    {:os_pid, native} = Port.info(port, :os_pid)

    {_, 0} =
      ProcessCommand.run("/bin/kill", ["-KILL", Integer.to_string(native)], stderr_to_stdout: true)

    assert_receive {:bridge_lost, ^connection, ^generation, %{effect: ^effect}}, 2_000
    %{s | interrupted: true}
  end

  defp remaining(until), do: max(0, until - now())
  defp now, do: System.monotonic_time(:millisecond)
end
