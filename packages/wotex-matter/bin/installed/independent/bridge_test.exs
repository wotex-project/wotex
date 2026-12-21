defmodule InstalledBridge.IndependentTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias InstalledBridge.Peer
  alias Wotex.Matter.SoftwareExposedBridge, as: Bridge

  @light {:read, 3, 6, 0}
  @sensor {:read, 4, 0x0402, 0}
  @enable {:invoke, 3, 6, 1}
  @disable {:invoke, 3, 6, 0}

  @tag timeout: 90_000
  test "an independent controller observes only the allowed changes" do
    fixture = JSON.decode!(File.read!("/run/bridge/fixture.json"))
    root = Bridge.prepare!(fixture, "independent")

    on_exit(fn ->
      File.rm_rf!(root)
      File.rm_rf!("/run/controller")
    end)

    {:ok, owner} = Bridge.start_link(parent: self(), fixture: fixture, root: root)
    monitor = Process.monitor(owner)
    port = Peer.start!()

    try do
      expect(port, "subscribed")
      first = events(:allow)
      assert paths(first) == [@light, @sensor, @light]

      true = Port.command(port, "on\n")
      expect(port, "changed")
      change = events(:allow)
      assert [@enable | reads] = paths(change)
      assert reads != [] and Enum.all?(reads, &(&1 == @light))

      :ok = Bridge.call(owner, {:allowed, false})
      true = Port.command(port, "deny\n")
      expect(port, "refused")
      denied = events(:deny)
      assert paths(denied) == [@disable]

      :ok = Bridge.call(owner, {:allowed, true})
      true = Port.command(port, "allow\n")
      expect(port, "closed")
      assert_receive {^port, {:exit_status, 0}}, 5_000
      final = events(:allow)
      assert [@light, @disable | reads] = paths(final)
      assert reads != [] and Enum.all?(reads, &(&1 == @light))

      identities = Enum.map(first ++ change ++ denied ++ final, &elem(&1, 1))
      assert length(Enum.uniq(identities)) == 1
      :ok = Bridge.call(owner, :close)
      assert_receive {:DOWN, ^monitor, :process, ^owner, :normal}, 5_000
      assert events(:allow) == []
      refute_received {^port, _}
    after
      if Port.info(port), do: Port.close(port)
      if Process.alive?(owner), do: GenServer.stop(owner)
    end
  end

  defp expect(port, line) do
    receive do
      {^port, {:data, {:eol, ^line}}} -> :ok
      {^port, _} -> flunk("independent controller stopped or sent invalid output")
    after
      45_000 -> flunk("independent controller missed a deadline")
    end
  end

  defp paths(events), do: Enum.map(events, &elem(&1, 0))

  defp events(decision) do
    receive do
      {:bridge_policy, request, context} ->
        identity = identity(request)
        %{endpoint: endpoint, cluster: cluster, member: member} = request.path
        path = {request.operation, endpoint, cluster, member}
        true = context.metadata.matter_bridge.request == request
        if decision == :allow, do: applied(path, context.request_id)
        [{path, identity} | events(decision)]

      {:bridge_lost, _, _, _} ->
        flunk("bridge lost")
    after
      0 ->
        refute_received {:bridge_handler, _, _, _, _}
        refute_received {:bridge_approved, _, _}
        []
    end
  end

  defp identity(request) do
    %{principal: principal, fabric_scope: scope} = request
    assert principal.auth_mode == :case
    refute principal.is_commissioning
    assert principal.subject == 770_001
    assert scope.fabric_id == 55
    assert scope.bridge_node == 780_001
    assert byte_size(scope.root_public_key) == 65 and byte_size(scope.noc_sha256) == 32
    {request.generation, principal, scope}
  end

  defp applied(path, id) do
    {operation, name} =
      case path do
        @light -> {:readproperty, "value"}
        @sensor -> {:readproperty, "temperature"}
        invoke when invoke in [@enable, @disable] -> {:invokeaction, "set"}
      end

    assert_receive {:bridge_handler, _, ^operation, ^name, %{request_id: ^id}}, 1_000
    assert_receive {:bridge_approved, ^id, {:ok, :applied}}, 1_000
  end
end
