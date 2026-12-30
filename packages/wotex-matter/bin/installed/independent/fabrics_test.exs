defmodule InstalledBridge.FabricsTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias InstalledBridge.{Peer, Records}
  alias Wotex.Matter.Native.ProcessCommand
  alias Wotex.Matter.SoftwareExposedBridge, as: Bridge

  @principals [{55, 770_001, 780_001}, {56, 770_002, 780_002}]
  @paths %{
    "light" => {:read, 3, 6, 0},
    "baseline" => {:read, 3, 6, 0},
    "sensor" => {:read, 4, 1026, 0},
    "watch" => {:read, 3, 6, 0},
    "on" => {:invoke, 3, 6, 1},
    "off" => {:invoke, 3, 6, 0},
    "denied-on" => {:invoke, 3, 6, 1},
    "fresh" => {:write, 3, 6, 0x4003},
    "startup" => {:read, 3, 6, 0x4003},
    "members" => {:invoke, 3, 4, 2},
    "add" => {:invoke, 3, 4, 0},
    "denied-view" => {:invoke, 3, 4, 1},
    "remove" => {:invoke, 3, 4, 3},
    "store" => {:invoke, 3, 98, 4},
    "scene" => {:invoke, 3, 98, 1},
    "scene-absent" => {:invoke, 3, 98, 1},
    "recall" => {:invoke, 3, 98, 5},
    "remove-scene" => {:invoke, 3, 98, 2}
  }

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
        stores: %{"a" => 1, "b" => 1},
        ports: %{},
        epochs: %{},
        deadline: now() + 180_000,
        identities: %{},
        traces: %{},
        interrupted: false
      }

      state = start_bridge(state)
      final = Records.plan!(id) |> Enum.with_index(1) |> Enum.reduce(state, &step/2)
      assert final.ports == %{}
      assert now() <= final.deadline
      :ok = Bridge.call(final.owner, :close)
      refute_received {:bridge_policy, _, _}
      refute_received {:bridge_handler, _, _, _, _}
      refute_received {:bridge_approved, _, _}
      assert fini?(final)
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

  defp fini?(s) do
    assert Map.has_key?(s.traces, "a") and Map.has_key?(s.traces, "b")
    assert s.traces["a"].fabric_scope.root_public_key != s.traces["b"].fabric_scope.root_public_key
    true
  end

  defp start_bridge(s) do
    {:ok, owner} =
      Bridge.start_link(parent: self(), fixture: s.fixture, root: s.root, principals: @principals)

    Process.put(:current_bridge, owner)
    Map.put(s, :owner, owner)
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
    s = trace(s, who, name, version)
    s = %{s | versions: versions}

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
    port = Peer.start!(s.case, who, s.generation, s.stores[who])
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
    %{s | stores: %{"a" => 1, "b" => 2}, generation: s.generation + 1}
  end

  defp control(command, s) when command in ~w(pin repin) do
    :ok = Bridge.call(s.owner, {:pin_principal, s.traces["b"]})
    s
  end

  defp control("idle-loss", s), do: kill_owned(s, s.traces["b"].generation, :none)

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
    assert_receive {:bridge_policy, request, context}, 5_000
    assert path(request) == {:invoke, 3, 6, 1}
    assert request.fabric_scope.fabric_id == 55
    assert_receive {:bridge_handler, worker, :invokeaction, "set", ^context}, 1_000
    monitor = Process.monitor(worker)
    s = kill_owned(s, request.generation, :unknown)
    assert_receive {:DOWN, ^monitor, :process, ^worker, _}, 2_000
    s
  end

  defp kill_owned(s, generation, effect) do
    connection = Bridge.call(s.owner, :connection)
    {:links, links} = Process.info(connection, :links)
    [port] = Enum.filter(links, &is_port/1)
    {:os_pid, native} = Port.info(port, :os_pid)

    {_, 0} =
      ProcessCommand.run("/bin/kill", ["-KILL", Integer.to_string(native)], stderr_to_stdout: true)

    assert_receive {:bridge_lost, ^connection, ^generation, %{effect: ^effect}}, 2_000
    %{s | interrupted: true}
  end

  defp trace(s, who, name, version) do
    records = policies([])
    expected = @paths[name]

    cond do
      name == "pair" ->
        assert Enum.all?(records, fn {r, _} -> r.operation == :read end)

      expected == nil ->
        assert records == []

      true ->
        assert [{request, _}] = records
        assert path(request) == expected
        if name == "fresh", do: assert(request.data_version == version)
    end

    result =
      Enum.reduce(records, s, fn {request, context}, acc ->
        assert context.metadata.matter_bridge.request == request
        next = check_identity(acc, request, who)

        unless name in ["denied-on", "denied-view"] do
          assert_receive {:bridge_handler, _, operation, member, ^context}, 1_000
          assert {operation, member} == handler(path(request))

          if member in ["set", "value", "temperature"] do
            id = context.request_id
            assert_receive {:bridge_approved, ^id, {:ok, :applied}}, 1_000
          end
        end

        next
      end)

    refute_received {:bridge_handler, _, _, _, _}
    refute_received {:bridge_approved, _, _}
    result
  end

  defp policies(acc) do
    receive do
      {:bridge_policy, request, context} -> policies([{request, context} | acc])
      {:bridge_lost, _, _, _} -> flunk("unexpected bridge loss")
    after
      0 -> Enum.reverse(acc)
    end
  end

  defp check_identity(s, request, who) do
    %{principal: principal, fabric_scope: scope} = request
    assert principal.auth_mode == :case and not principal.is_commissioning

    assert {scope.fabric_id, principal.subject, scope.bridge_node} ==
             Enum.at(@principals, if(who == "a", do: 0, else: 1))

    assert byte_size(scope.root_public_key) == 65 and byte_size(scope.noc_sha256) == 32
    key = {who, s.stores[who]}
    identity = {scope.root_public_key, scope.noc_sha256}
    assert Map.get(s.identities, key, identity) == identity

    if key == {"b", 2} do
      {old_key, old_noc} = Map.fetch!(s.identities, {"b", 1})
      refute scope.root_public_key == old_key
      refute scope.noc_sha256 == old_noc
    end

    %{s | identities: Map.put(s.identities, key, identity), traces: Map.put(s.traces, who, request)}
  end

  defp handler({:read, 4, _, _}), do: {:readproperty, "temperature"}
  defp handler({:read, 3, 6, 0}), do: {:readproperty, "value"}
  defp handler({:read, 3, 6, 0x4003}), do: {:readproperty, "startup"}
  defp handler({:read, 3, 6, 0x4001}), do: {:readproperty, "duration"}
  defp handler({:read, 3, 6, 0x4002}), do: {:readproperty, "wait"}
  defp handler({:read, 3, 3, 0}), do: {:readproperty, "identify"}
  defp handler({:write, 3, 6, 0x4003}), do: {:writeproperty, "startup"}
  defp handler({:invoke, 3, 6, _}), do: {:invokeaction, "set"}
  defp handler({:invoke, _, _, _}), do: {:invokeaction, "protocol"}

  defp path(request),
    do: {request.operation, request.path.endpoint, request.path.cluster, request.path.member}

  defp remaining(until), do: max(0, until - now())
  defp now, do: System.monotonic_time(:millisecond)
end
