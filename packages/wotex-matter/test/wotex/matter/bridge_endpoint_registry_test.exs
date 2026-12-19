defmodule Wotex.Matter.BridgeEndpointRegistryTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Matter.Bridge.EndpointRegistry, as: Registry
  alias Wotex.Matter.Error

  test "allocation, removal and re-add never rebind a former endpoint" do
    assert {:ok, empty} = Registry.new(max_endpoint: 5)
    assert {:ok, 3, first} = Registry.allocate(empty, "device-a")
    assert {:ok, 3, ^first} = Registry.allocate(first, "device-a")
    assert {:ok, 4, second} = Registry.allocate(first, "device-b")
    assert {:ok, "device-a"} = Registry.thing(second, 3)
    assert {:ok, 4} = Registry.endpoint(second, "device-b")

    assert {:ok, removed} = Registry.remove(second, "device-a")
    assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.thing(removed, 3)
    assert {:ok, 5, readded} = Registry.allocate(removed, "device-a")
    assert {:ok, 5} = Registry.endpoint(readded, "device-a")
    assert {:error, %Error{code: :endpoint_limit}} = Registry.allocate(readded, "device-c")
    assert Registry.snapshot(readded).tombstones == [3]
  end

  test "restart snapshot preserves high water mark and rejects collision or rewind" do
    {:ok, empty} = Registry.new(first_endpoint: 10, max_endpoint: 12)
    {:ok, 10, state} = Registry.allocate(empty, "source-a")
    {:ok, 11, state} = Registry.allocate(state, "source-b")
    {:ok, state} = Registry.remove(state, "source-a")
    snapshot = Registry.snapshot(state)
    assert snapshot.next_endpoint == 12
    assert snapshot.active == [{"source-b", 11}]
    assert snapshot.tombstones == [10]

    assert {:ok, restored} = Registry.restore(snapshot)
    assert Registry.snapshot(restored) == snapshot
    assert {:ok, 12, _} = Registry.allocate(restored, "source-c")

    invalid = [
      %{snapshot | next_endpoint: 11},
      %{snapshot | active: [{"source-b", 11}, {"source-b", 10}]},
      %{snapshot | active: [{"source-b", 11}, {"other", 11}]},
      %{snapshot | tombstones: [11]},
      %{snapshot | tombstones: [10, 10]},
      %{snapshot | version: 2},
      Map.put(snapshot, :unexpected, 1)
    ]

    for value <- invalid do
      assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.restore(value)
    end
  end

  test "invalid identities and bounds fail without allocation" do
    assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.new(first_endpoint: 2)
    assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.new(max_endpoint: 2)
    assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.new(bogus: 1)
    assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.new(:bad)
    assert {:ok, state} = Registry.new(max_endpoint: 3)

    for id <- ["", :not_binary, :binary.copy("x", 257)] do
      assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.allocate(state, id)
    end

    assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.allocate(:bad, "id")
    assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.remove(state, "absent")
    assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.remove(:bad, "id")
    assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.endpoint(state, "absent")
    assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.endpoint(:bad, "id")
    assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.thing(state, 3)
    assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.thing(:bad, 3)
    assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.restore(%{})
  end

  test "a restore accounts for every issued ID exactly once before reusing a Thing" do
    {:ok, empty} = Registry.new(first_endpoint: 100, max_endpoint: 104)
    {:ok, 100, one} = Registry.allocate(empty, <<0, 255>>)
    {:ok, 101, two} = Registry.allocate(one, "sensor")
    {:ok, 102, three} = Registry.allocate(two, "retired")
    {:ok, four} = Registry.remove(three, <<0, 255>>)
    {:ok, five} = Registry.remove(four, "retired")
    snapshot = Registry.snapshot(five)

    assert {:ok, ^five} = Registry.restore(%{snapshot | tombstones: [102, 100]})
    assert {:ok, 103, _} = Registry.allocate(five, <<0, 255>>)

    for damaged <- [
          %{snapshot | active: []},
          %{snapshot | tombstones: [100]},
          %{snapshot | next_endpoint: 104},
          %{snapshot | tombstones: [101, 100]},
          %{snapshot | tombstones: [100, 100]},
          %{snapshot | active: [{"sensor", 101}, {"sensor", 102}], tombstones: [100]},
          %{snapshot | active: [{"sensor", 101}, {"other", 101}], tombstones: [100]}
        ] do
      assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.restore(damaged)
    end
  end

  test "improper lists and history beyond the configured space are structured refusals" do
    {:ok, empty} = Registry.new(max_endpoint: 4)
    {:ok, 3, allocated} = Registry.allocate(empty, "sensor")
    snapshot = Registry.snapshot(allocated)

    for damaged <- [
          %{snapshot | active: [{"sensor", 3} | :truncated]},
          %{snapshot | active: [], tombstones: [3 | :truncated]},
          %{snapshot | active: [{:sensor, 3}]},
          %{snapshot | active: [{}]},
          %{snapshot | active: [{:binary.copy("a", 257), 3}]},
          %{snapshot | active: [], tombstones: [3.0]},
          %{snapshot | tombstones: List.duplicate(3, 65_533)}
        ] do
      assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.restore(damaged)
    end

    for options <- [
          [{:max_endpoint, 4} | :truncated],
          [max_endpoint: 4, max_endpoint: 4],
          [first_endpoint: 3, max_endpoint: 4, max_endpoint: 4],
          List.duplicate({:first_endpoint, 3}, 65_533)
        ] do
      assert {:error, %Error{code: :invalid_endpoint_catalogue}} = Registry.new(options)
    end
  end

  test "the last available endpoint survives a full restart without wrapping" do
    {:ok, empty} = Registry.new()
    retired = Enum.to_list(3..65_533)
    snapshot = %{Registry.snapshot(empty) | tombstones: retired, next_endpoint: 65_534}
    assert {:ok, restored} = Registry.restore(snapshot)
    final = :binary.copy(<<0, 255>>, 128)
    assert {:ok, 65_534, last} = Registry.allocate(restored, final)
    assert {:ok, ^last} = Registry.restore(Registry.snapshot(last))
    assert {:ok, 65_534, ^last} = Registry.allocate(last, final)
    assert {:ok, removed} = Registry.remove(last, final)
    assert {:ok, retired_all} = Registry.restore(Registry.snapshot(removed))
    assert {:error, %Error{code: :endpoint_limit}} = Registry.allocate(retired_all, final)
  end

  test "a deterministic 256-device simulation survives restore and never reuses an ID" do
    {:ok, empty} = Registry.new(max_endpoint: 258)

    {state, allocated} =
      Enum.reduce(1..256, {empty, MapSet.new()}, fn number, {registry, ids} ->
        thing = "device-#{number}"
        assert {:ok, endpoint, updated} = Registry.allocate(registry, thing)
        assert MapSet.member?(ids, endpoint) == false
        {updated, MapSet.put(ids, endpoint)}
      end)

    assert MapSet.size(allocated) == 256

    assert {:ok, restored} =
             state
             |> Registry.snapshot()
             |> Registry.restore()

    assert Registry.snapshot(restored) == Registry.snapshot(state)

    {:ok, removed} = Registry.remove(restored, "device-1")
    assert {:error, %Error{code: :endpoint_limit}} = Registry.allocate(removed, "replacement")
  end
end
