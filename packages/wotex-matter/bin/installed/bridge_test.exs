defmodule InstalledBridgeTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Matter.Bridge.{ClockProjection, Consumer, EndpointRegistry, Observation}
  alias Wotex.Matter.Error
  alias Wotex.Runtime.{Context, ExposedThing}
  alias Wotex.ThingDescription

  @light <<0, 255>>
  @sensor "temperature"
  @generation <<1::128>>
  @replacement <<2::128>>
  @invoke {@light, 3, 6, 1, :invoke}
  @write {@light, 3, 6, 0x4001, :write}
  @read {@sensor, 4, 0x0402, 0, :read}

  @tag :tmp_dir
  test "a saved endpoint history preserves live and retired identities", %{tmp_dir: root} do
    {:ok, empty} = EndpointRegistry.new(max_endpoint: 5)
    {:ok, 3, one} = EndpointRegistry.allocate(empty, @light)
    {:ok, 4, two} = EndpointRegistry.allocate(one, @sensor)
    {:ok, remaining} = EndpointRegistry.remove(two, @light)
    snapshot = EndpointRegistry.snapshot(remaining)
    assert snapshot.active == [{@sensor, 4}]
    assert snapshot.tombstones == [3]
    path = Path.join(root, "endpoints")
    File.write!(path, :erlang.term_to_binary(snapshot, [:deterministic]))
    saved = :erlang.binary_to_term(File.read!(path), [:safe])
    assert {:ok, restored} = EndpointRegistry.restore(saved)
    assert {:ok, 4, ^restored} = EndpointRegistry.allocate(restored, @sensor)
    assert {:ok, 5, full} = EndpointRegistry.allocate(restored, @light)
    assert {:error, %Error{code: :endpoint_limit}} = EndpointRegistry.allocate(full, "third")

    for bad <- [%{saved | active: []}, %{saved | tombstones: []}, %{saved | tombstones: [4]}] do
      assert {:error, %Error{code: :invalid_endpoint_catalogue}} = EndpointRegistry.restore(bad)
    end
  end

  test "a light and a sensor reach their own public handlers only after approval" do
    owner = start_owner(@generation)

    for {id, key, operation, name, input} <- [
          {1, @invoke, :invokeaction, "on", :turn_on},
          {2, @read, :readproperty, "measured", nil},
          {3, @write, :writeproperty, "on_time", 42}
        ] do
      assert {:ok, ^id} = submit(owner, @generation, key, id)
      collect(owner, @generation, id, "completed")

      assert {:stage, :policy, %Context{} = context, request} = next_stage()
      assert context.request_id == "matter-bridge:#{hex(@generation)}:#{id}"
      assert context.deadline == 1498

      assert context.metadata.matter_bridge == %{
               request: request,
               operation: operation,
               affordance_name: name
             }

      assert request.thing == elem(key, 0)
      assert request.path.endpoint == elem(key, 1)
      assert request.principal.fabric_index == 1
      assert request.fabric_scope.fabric_id == 7
      assert {:stage, :input, ^context, _} = next_stage()
      assert {:stage, :handler, ^context, {^name, ^input}} = next_stage()
      assert {:stage, :result, ^context, {:ok, ^input}} = next_stage()
    end

    refute_received {:stage, _, _, _}
  end

  test "a denied fabric and a retired endpoint cannot enter a handler" do
    {:ok, previous} =
      EndpointRegistry.restore(%{
        version: 1,
        first_endpoint: 3,
        max_endpoint: 5,
        next_endpoint: 5,
        active: [{@sensor, 4}],
        tombstones: [3]
      })

    {:ok, 5, restored} = EndpointRegistry.allocate(previous, @light)
    {:ok, endpoint} = EndpointRegistry.endpoint(restored, @light)
    owner = start_owner(@generation, light_endpoint: endpoint)
    live = put_elem(@invoke, 1, endpoint)

    assert {:ok, 1} = submit(owner, @generation, live, 1, 8)
    collect(owner, @generation, 1, "denied")
    assert {:stage, :policy, _, %{fabric_scope: %{fabric_id: 8}}} = next_stage()
    assert {:ok, 2} = submit(owner, @generation, @invoke, 2)
    collect(owner, @generation, 2, "denied")
    refute_received {:stage, _, _, _}

    assert {:ok, 3} = submit(owner, @generation, live, 3)
    collect(owner, @generation, 3, "completed")
    assert {:stage, :policy, _, %{path: %{endpoint: ^endpoint}}} = next_stage()
    assert_receive {:stage, :handler, _, {"on", :turn_on}}
  end

  test "sixteen staged results retain credit while another generation still runs" do
    owner = start_owner(@generation)
    other = start_owner(@replacement)

    for id <- 1..16 do
      assert {:ok, ^id} = submit(owner, @generation, @read, id)
      assert_receive {:wotex_matter_bridge_ready, ^owner, @generation, ^id}, 1000
    end

    assert {:error, %Error{code: :busy}} = submit(owner, @generation, @read, 17)
    assert {:ok, 1} = submit(other, @replacement, @read, 1)
    collect(other, @replacement, 1, "completed")
    for id <- 1..16, do: take(owner, @generation, id, "completed")
    assert {:ok, 18} = submit(owner, @generation, @read, 18)
    collect(owner, @generation, 18, "completed")
    assert :ok = Consumer.close(owner)
    assert {:ok, 2} = submit(other, @replacement, @read, 2)
    collect(other, @replacement, 2, "completed")
  end

  test "an expired mutation retires the blocked worker once and cannot be replayed" do
    receiver = self()

    block = fn _, _ ->
      Process.flag(:trap_exit, true)
      send(receiver, {:entered, self()})

      receive do
        :resume -> {:ok, true}
      end
    end

    owner = start_owner(@generation, blocked_handler: block)
    assert {:ok, 1} = submit(owner, @generation, @invoke, 1)
    assert_receive {:entered, worker}, 1000
    monitor = Process.monitor(worker)
    collect(owner, @generation, 1, "unknown")
    refute Process.alive?(worker)
    assert_receive {:DOWN, ^monitor, :process, ^worker, _}, 1000

    owner_monitor = Process.monitor(owner)
    assert {:error, %Error{code: :invalid_frame}} = submit(owner, @generation, @invoke, 1)
    assert_receive {:DOWN, ^owner_monitor, :process, ^owner, :normal}, 1000
    refute_received {:entered, _}
    refute_received {:stage, :result, _, _}
  end

  test "observations and replies belong to an explicit endpoint and generation" do
    for {id, thing, endpoint, reachable, on, temperature} <- [
          {1, @light, 3, true, true, nil},
          {2, @sensor, 4, true, nil, -125},
          {3, @sensor, 4, false, nil, nil}
        ] do
      approved = %{
        thing: thing,
        endpoint: endpoint,
        reachable: reachable,
        on_off: on,
        temperature: temperature
      }

      assert {:ok, bytes} = Observation.encode(@generation, id, approved)
      assert String.ends_with?(bytes, "\n")

      assert JSON.decode!(bytes) == %{
               "backend" => "matter-bridge",
               "type" => "observation",
               "v" => 1,
               "generation" => hex(@generation),
               "thing" => hex(thing),
               "endpoint" => endpoint,
               "id" => to_string(id),
               "reachable" => reachable,
               "on_off" => on,
               "temperature" => temperature
             }

      for outcome <- [:applied, :refused] do
        receipt =
          frame(%{
            "type" => "observation-receipt",
            "generation" => hex(@generation),
            "id" => to_string(id),
            "outcome" => to_string(outcome)
          })

        assert {:ok, ^outcome} = Observation.decode_receipt(receipt, @generation, id)
        assert {:error, %Error{}} = Observation.decode_receipt(receipt, @replacement, id)
        assert {:error, %Error{}} = Observation.decode_receipt(receipt, @generation, id + 1)
      end
    end
  end

  defp next_stage do
    assert_receive {:stage, _, _, _} = stage
    stage
  end

  defp start_owner(generation, options \\ []) do
    receiver = self()
    endpoint = Keyword.get(options, :light_endpoint, 3)
    blocked_handler = Keyword.get(options, :blocked_handler)

    light =
      exposed(
        "Light",
        [{"on_time", :writeproperty}, {"on", :invokeaction}],
        receiver,
        blocked_handler
      )

    sensor = exposed("Temperature", [{"measured", :readproperty}], receiver, nil)

    routes = %{
      @read => route(sensor, :readproperty, "measured", receiver),
      put_elem(@write, 1, endpoint) => route(light, :writeproperty, "on_time", receiver),
      put_elem(@invoke, 1, endpoint) => route(light, :invokeaction, "on", receiver)
    }

    options = [
      generation: generation,
      receiver: receiver,
      clock: fn -> 1002 end,
      routes: routes,
      policy: fn request, context ->
        send(receiver, {:stage, :policy, context, request})
        if request.fabric_scope.fabric_id == 7, do: :allow, else: :deny
      end
    ]

    start_supervised!({Consumer, options}, id: make_ref())
  end

  defp exposed(title, bindings, receiver, blocked) do
    td = %{
      "@context" => "https://www.w3.org/2022/wot/td/v1.1",
      "title" => title,
      "securityDefinitions" => %{"local" => %{"scheme" => "nosec"}},
      "security" => ["local"]
    }

    td =
      Enum.reduce(bindings, td, fn {name, operation}, acc ->
        group = if operation == :invokeaction, do: "actions", else: "properties"
        affordance = %{"forms" => [%{"href" => "https://example.test/" <> name}]}
        Map.put(acc, group, %{name => affordance})
      end)

    handlers =
      Map.new(bindings, fn {name, operation} ->
        handler = fn input, context ->
          send(receiver, {:stage, :handler, context, {name, input}})
          {:ok, input}
        end

        {{operation, name}, if(operation == :invokeaction, do: blocked || handler, else: handler)}
      end)

    {:ok, value} = ThingDescription.from_map(td)
    {:ok, exposed} = ExposedThing.new(value, handlers)
    exposed
  end

  defp route(exposed, operation, name, receiver) do
    %{
      exposed: exposed,
      operation: operation,
      name: name,
      input: fn payload, context ->
        send(receiver, {:stage, :input, context, payload})

        case {operation, payload} do
          {:invokeaction, {:tlv, <<21, 24>>}} -> {:ok, :turn_on}
          {:writeproperty, {:u16, value}} -> {:ok, value}
          {:readproperty, nil} -> {:ok, nil}
        end
      end,
      result: fn result, context ->
        send(receiver, {:stage, :result, context, result})

        case result do
          {:ok, _} -> :completed
          _ -> :unknown
        end
      end
    }
  end

  # These protocol inputs are synthetic. No network session is established.
  defp submit(owner, generation, {thing, endpoint, cluster, member, operation}, id, fabric \\ 7) do
    payload =
      case operation do
        :read -> nil
        :write -> %{"kind" => "u16", "value" => 42}
        :invoke -> %{"kind" => "tlv", "value" => "1518"}
      end

    bytes =
      frame(%{
        "type" => "request",
        "generation" => hex(generation),
        "id" => to_string(id),
        "deadline_ms" => "9500",
        "thing" => hex(thing),
        "operation" => to_string(operation),
        "path" => %{"endpoint" => endpoint, "cluster" => cluster, "member" => member},
        "principal" => %{
          "fabric_index" => 1,
          "auth_mode" => "case",
          "subject" => "12",
          "cats" => [0, 0, 0],
          "is_commissioning" => false
        },
        "fabric_scope" => %{
          "epoch" => "1",
          "fabric_id" => to_string(fabric),
          "bridge_node" => "11",
          "root_public_key" => "04" <> String.duplicate("10", 64),
          "noc_sha256" => String.duplicate("ab", 32)
        },
        "flags" => %{
          "expanded" => false,
          "timed" => false,
          "fabric_filtered" => false,
          "allows_large_payload" => false
        },
        "list" => %{"operation" => "not-list", "index" => 0},
        "data_version" => nil,
        "payload" => payload
      })

    {:ok, projection} = ClockProjection.new(generation, 1000, 1002, 9000, {1, 1})
    Consumer.submit(owner, bytes, projection)
  end

  defp collect(owner, generation, id, outcome) do
    assert_receive {:wotex_matter_bridge_ready, ^owner, ^generation, ^id}, 2000
    take(owner, generation, id, outcome)
  end

  defp take(owner, generation, id, outcome) do
    assert {:ok, bytes} = Consumer.take_result(owner, id)
    assert String.ends_with?(bytes, "\n")

    assert JSON.decode!(bytes) == %{
             "v" => 1,
             "backend" => "matter-bridge",
             "type" => "result",
             "generation" => hex(generation),
             "id" => to_string(id),
             "outcome" => outcome
           }

    assert {:error, %Error{code: :invalid_request}} = Consumer.take_result(owner, id)
    refute_received {:wotex_matter_bridge_ready, ^owner, ^generation, ^id}
  end

  defp frame(fields),
    do: JSON.encode!(Map.merge(%{"v" => 1, "backend" => "matter-bridge"}, fields)) <> "\n"

  defp hex(bytes), do: Base.encode16(bytes, case: :lower)
end
