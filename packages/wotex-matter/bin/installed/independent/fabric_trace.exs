defmodule InstalledBridge.FabricTrace do
  @moduledoc false

  import ExUnit.Assertions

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

  @limit 256

  @doc "Returns the two expected CASE principals in commissioning order."
  @spec principals() :: list()
  def principals, do: @principals

  @doc "Keeps identities and seen ids across reopen, never a live request or subscription."
  @spec open!(map() | nil, binary()) :: map()
  def open!(previous, generation) do
    trace =
      previous ||
        %{
          generations: MapSet.new(),
          seen: MapSet.new(),
          identities: %{},
          stores: %{"a" => 1, "b" => 1}
        }

    refute MapSet.member?(trace.generations, generation)

    Map.merge(trace, %{
      generation: generation,
      generations: MapSet.put(trace.generations, generation),
      last: %{},
      watched: %{}
    })
  end

  @doc "Forgets the removed client's pending reads and forces a different identity."
  @spec replace!(map()) :: map()
  def replace!(trace) do
    assert trace.stores["b"] == 1
    assert Map.has_key?(trace.identities, {"b", 1})

    %{
      trace
      | stores: %{"a" => 1, "b" => 2},
        last: Map.delete(trace.last, "b"),
        watched: Map.delete(trace.watched, "b")
    }
  end

  @doc "Checks the mutating request before stopping its bridge while the handler runs."
  @spec interrupt!(map()) :: {map(), pid()}
  def interrupt!(trace) do
    assert_receive {:bridge_policy, request, context}, 5_000
    assert path(request) == @paths["on"]
    next = identify!(trace, {request, context}, "a")
    assert_receive {:bridge_handler, worker, :invokeaction, "set", ^context}, 1_000
    {next, worker}
  end

  @doc "Consumes just the requested operation and any independently authorized report reads."
  @spec step!(map(), String.t(), String.t(), integer() | nil) :: map()
  def step!(trace, who, name, version) do
    rows = policies([], @limit - MapSet.size(trace.seen))

    trace =
      case name do
        "pair" ->
          Enum.reduce(rows, trace, fn {r, _} = row, acc ->
            assert r.operation == :read
            checked!(acc, row, who, name)
          end)

        _ ->
          requested!(trace, who, name, version, rows)
      end

    case name do
      "watch" ->
        refute Map.has_key?(trace.watched, who)
        %{trace | watched: Map.put(trace.watched, who, 0)}

      "report" ->
        # A heartbeat or a direct read cannot pay for an observed change.
        count = Map.fetch!(trace.watched, who)
        assert count > 0
        %{trace | watched: Map.put(trace.watched, who, count - 1)}

      _ ->
        trace
    end
  end

  @doc "Joins late subscription reads and refuses any unaccounted bridge activity."
  @spec finish!(map()) :: :ok
  def finish!(trace) do
    trace = step!(trace, "a", "finish", nil)
    {key_a, _} = Map.fetch!(trace.identities, {"a", 1})
    {key_b, _} = Map.fetch!(trace.identities, {"b", trace.stores["b"]})
    refute key_a == key_b
    refute_received {:bridge_policy, _, _}
    refute_received {:bridge_handler, _, _, _, _}
    refute_received {:bridge_approved, _, _}
    refute_received {:bridge_lost, _, _, _}
    :ok
  end

  defp requested!(trace, who, name, version, rows) do
    expected = @paths[name]

    {matches, reports} =
      Enum.split_with(rows, fn {r, _} ->
        path(r) == expected and r.fabric_scope.fabric_id == fabric(who)
      end)

    case matches do
      [] ->
        assert is_nil(expected)
        Enum.reduce(reports, trace, &report!/2)

      [{request, _} = direct | additional] ->
        if name == "fresh", do: assert(request.data_version == version)
        trace = checked!(trace, direct, who, name)
        Enum.reduce(reports ++ additional, trace, &report!/2)
    end
  end

  # Local cancellation closes delivery immediately. A peer can still be
  # rendering a report until it sees the closed subscription.
  defp report!({request, _} = row, trace) do
    assert path(request) == @paths["light"]
    who = Enum.find(Map.keys(trace.watched), &(fabric(&1) == request.fabric_scope.fabric_id))
    assert who in ["a", "b"]
    trace = checked!(trace, row, who, "report")
    %{trace | watched: Map.update!(trace.watched, who, &(&1 + 1))}
  end

  defp checked!(trace, {request, context} = row, who, name) do
    trace = identify!(trace, row, who)

    if name in ["denied-on", "denied-view"] do
      refute_received {:bridge_handler, _, _, _, ^context}
    else
      assert_receive {:bridge_handler, _, operation, member, ^context}, 1_000
      assert {operation, member} == handler(path(request))

      if member in ["set", "value", "temperature"] do
        id = context.request_id
        assert_receive {:bridge_approved, ^id, {:ok, :applied}}, 1_000
      end
    end

    trace
  end

  defp policies(acc, remaining) do
    receive do
      {:bridge_policy, request, context} ->
        assert remaining > 0
        policies([{request, context} | acc], remaining - 1)

      {:bridge_lost, _, _, _} ->
        flunk("unexpected bridge loss")
    after
      0 -> Enum.reverse(acc)
    end
  end

  defp identify!(trace, {request, context}, who) do
    assert context.metadata.matter_bridge.request == request
    assert request.generation == trace.generation
    event = {request.generation, request.id}
    assert MapSet.size(trace.seen) < @limit
    refute MapSet.member?(trace.seen, event)
    %{principal: principal, fabric_scope: scope} = request
    assert principal.auth_mode == :case and not principal.is_commissioning
    assert {scope.fabric_id, principal.subject, scope.bridge_node} == principal(who)

    assert byte_size(scope.root_public_key) == 65 and byte_size(scope.noc_sha256) == 32
    key = {who, trace.stores[who]}
    identity = {scope.root_public_key, scope.noc_sha256}
    assert Map.get(trace.identities, key, identity) == identity

    if key == {"b", 2} do
      {old_key, old_noc} = Map.fetch!(trace.identities, {"b", 1})
      refute scope.root_public_key == old_key
      refute scope.noc_sha256 == old_noc
    end

    %{
      trace
      | identities: Map.put(trace.identities, key, identity),
        seen: MapSet.put(trace.seen, event),
        last: Map.put(trace.last, who, request)
    }
  end

  defp principal("a"), do: hd(@principals)
  defp principal("b"), do: List.last(@principals)
  defp fabric(who), do: elem(principal(who), 0)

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
end
