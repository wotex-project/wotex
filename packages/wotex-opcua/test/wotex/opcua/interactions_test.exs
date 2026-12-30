Code.require_file("../../support/interaction_client.ex", __DIR__)

defmodule Wotex.OPCUA.InteractionsTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.{OPCUA, ThingDescription}
  alias Wotex.OPCUA.{Events, InteractionClient, Interactions, TestNosecCredentials, Transport}
  alias Wotex.Runtime.{ConsumedThing, Context, FormSelector, Request, Subscription}

  @td Jason.decode!(File.read!("priv/fixtures/interactions/thing.json"))
  @v Jason.decode!(File.read!("priv/fixtures/interactions/vectors.json"))
  @ns %{2 => "urn:cell"}
  @action %{
    kind: :action,
    name: "subtract",
    object_id: "ns=2;i=100",
    namespaces: @ns,
    href: hd(@td["actions"]["subtract"]["forms"])["href"],
    inputs: [{"left", "Int32"}, {"right", "Int32"}],
    outputs: [{"difference", "Int32"}]
  }
  @bound Map.merge(@action, %{
           input_schema: @td["actions"]["subtract"]["input"],
           output_schema: @td["actions"]["subtract"]["output"]
         })
  @event %{
    kind: :event,
    name: "alarm",
    namespaces: @ns,
    href: hd(@td["events"]["alarm"]["forms"])["href"]
  }
  @metadata %{
    "sequence" => 1,
    "position" => 0,
    "client_handle" => 1,
    "subscription" => 7,
    "publish_time" => 12,
    "generation" => 1
  }
  @target "opc.tcp://127.0.0.1:4840/server"

  defp consumer(changes \\ []) do
    {doc, changes} = Keyword.pop(changes, :document, @td)
    {action, changes} = Keyword.pop(changes, :action_route, @action)
    assert {:ok, td} = ThingDescription.from_map(doc)
    assert {:ok, profile} = OPCUA.profile(:interactions)
    assert {:ok, config} = Interactions.new(td, [action, @event])

    opts =
      Keyword.merge(
        [
          interactions: config,
          client: InteractionClient,
          test: self(),
          target: @target,
          endpoint: @target,
          security_mode: :sign_and_encrypt,
          security_policy: :basic256sha256,
          namespaces: @v["namespace_array"],
          reply: {:ok, @v["reply"]}
        ],
        changes
      )

    assert {:ok, consumer} =
             ConsumedThing.new(td,
               profiles: [profile],
               transports: %{opcua_interactions: {Transport, opts}},
               credentials: {TestNosecCredentials, nil}
             )

    consumer
  end

  defp context do
    {:ok, ctx} = Context.new(request_id: "test-1")
    ctx
  end

  test "WOP08-T1 invalid routes and policies fail before acquisition" do
    {:ok, td} = ThingDescription.from_map(@td)

    for routes <- [
          [],
          [@event, @event],
          [%{@action | object_id: "ns=2;i=1"}],
          [%{@action | namespaces: %{}}],
          [Map.put(@action, :owner, self())],
          [%{@action | inputs: []}],
          [%{@action | inputs: [{"right", "Int32"}, {"right", "Int32"}]}]
        ] do
      assert {:error, _} = Interactions.new(td, routes)
    end

    for changes <- [
          [security_mode: :none],
          [security_policy: :none],
          [target: "other"],
          [lifecycle: :oneshot]
        ] do
      assert {:error, _} =
               ConsumedThing.invoke_action(consumer(changes), "subtract", @v["input"], context())
    end

    refute_received :connected

    assert {:error, _} =
             ConsumedThing.invoke_action(
               consumer(namespaces: []),
               "subtract",
               @v["input"],
               context()
             )

    assert_received :closed
    refute_received {:call, _, _}
  end

  test "WOP08-T1 rejects ambiguous Forms, malformed arguments and missing ownership" do
    raw = @td["actions"]["subtract"]
    [form] = raw["forms"]

    for change <- [
          Map.put(raw, "forms", [form, form]),
          Map.delete(raw, "uav:componentOf"),
          Map.put(raw, "forms", [Map.put(form, "contentType", "application/json")]),
          Map.put(raw, "forms", [Map.delete(form, "op")])
        ] do
      doc = put_in(@td, ["actions", "subtract"], change)
      assert {:ok, td} = ThingDescription.from_map(doc)
      assert {:error, _} = Interactions.new(td, [@action])
    end

    for bad <- [nil, %{"left" => 1}, %{"left" => 2, "right" => 2, "extra" => 3}] do
      assert {:error, _} = Interactions.input(@bound, bad)
    end

    assert {:error, _} = Interactions.new(:bad, [])
    assert {:error, _} = Interactions.route(%{}, %{})
    assert {:error, _} = Interactions.verify(%{}, @action)

    assert {:ok, nil, _} =
             Interactions.output(
               %{inputs: [], outputs: [], output_schema: nil},
               %{"status" => 0, "outputs" => [], "input_argument_statuses" => []}
             )

    assert {:error, _} = Interactions.output(@bound, Map.put(@v["reply"], "outputs", [%{}]))
  end

  test "WOP08-T1 handoff verifies all approved routes and retains only the selected binding" do
    {:ok, td} = ThingDescription.from_map(@td)
    {:ok, profile} = OPCUA.profile(:interactions)
    {:ok, selection} = FormSelector.select(td, :action, "subtract", :invokeaction, [profile])
    request = Request.from_selection(selection, context(), @v["input"])

    for routes <- [[@event, @action], [@action, @event]] do
      assert {:ok, config} = Interactions.new(td, routes)

      assert {:ok, %{input_schema: schema, output_schema: output}} =
               Interactions.route(config, request)

      assert schema === @bound.input_schema
      assert output === @bound.output_schema
      assert {:error, _} = Interactions.route(config, %{request | resolved_href: @event.href})

      altered = Map.put(@event, :extra, true)
      assert {:error, _} = Interactions.route(%{config | routes: [@action, altered]}, request)
    end
  end

  test "WOP08-T2 Method has one ordered call on the correct owner" do
    assert {:ok, result} =
             ConsumedThing.invoke_action(consumer(), "subtract", @v["input"], context())

    assert result.payload == @v["projected"]
    assert result.request_id == "test-1"
    assert result.metadata.status == 0

    assert_received {:call,
                     %{
                       type: :call,
                       node_id: %{identifier: 101},
                       value: %{object_id: "ns=2;i=100", arguments: args}
                     }, t}

    assert t in 1..5000
    assert Jason.decode!(Jason.encode!(args)) == @v["expected_arguments"]
    assert_received :closed
    refute_received {:call, _, _}
    assert {:ok, []} = Interactions.input(%{inputs: [], input_schema: nil}, nil)

    for {type, bad} <- [{"Boolean", 1}, {"Int32", 2_147_483_648}, {"UInt32", -1}, {"Double", 1}] do
      assert {:error, _} =
               Interactions.input(%{inputs: [{"v", type}], input_schema: %{}}, %{"v" => bad})
    end
  end

  describe "WOP08-T7 Action DataSchema" do
    test "a narrower integer domain rejects a valid Variant before Session acquisition" do
      c = consumer()

      assert {:error, _} =
               ConsumedThing.invoke_action(c, "subtract", @v["outside_input"], context())

      refute_received :connected
      refute_received {:call, _, _}

      assert {:ok, _} =
               ConsumedThing.invoke_action(
                 c,
                 "subtract",
                 %{"left" => 100, "right" => 92},
                 context()
               )

      assert_received :connected
      assert_received {:call, _, _}
      assert_received :closed
    end

    test "bounds are conjunctive, including exact endpoints and zero" do
      check_operand("Int32", %{"minimum" => -4, "maximum" => 0, "multipleOf" => 2}, [-4, -2, 0], [
        -6,
        -3,
        2
      ])

      check_operand("UInt32", %{"exclusiveMinimum" => 0, "exclusiveMaximum" => 3}, [1, 2], [0, 3])
      check_operand("Int32", %{"minimum" => 11, "maximum" => 11}, [11], [10, 12])
      check_operand("Boolean", %{"const" => false}, [false], [true])
      check_operand("UInt32", %{"enum" => [0, 4_294_967_295]}, [0, 4_294_967_295], [1, -1])
    end

    test "Double steps use the round-tripping decimal representation without a tolerance" do
      check_operand("Double", %{"multipleOf" => 0.1}, [-0.3, -0.0, 0.3, 1.0e30], [
        0.30000000000000004,
        0.01,
        1
      ])

      check_operand("Double", %{"multipleOf" => 2.5e-8}, [5.0e-8, 2.5], [2.4e-8, 1.0e-300])
      check_operand("Double", %{"multipleOf" => 3}, [0.0, 3.0e100], [3.1, 1.0e100])
    end

    test "oneOf requires exactly one match and preserves the enclosing constraints" do
      check_operand(
        "Int32",
        %{
          "minimum" => 0,
          "oneOf" => [%{"maximum" => 3}, %{"minimum" => 3, "maximum" => 6}]
        },
        [0, 2, 4, 6],
        [-1, 3, 7]
      )

      branches = [
        %{"type" => "boolean"},
        %{"required" => ["missing"]},
        %{"properties" => %{"left" => %{"const" => 11}}},
        %{"properties" => %{"right" => %{"enum" => [2, 4]}}}
      ]

      doc = put_in(@td, ["actions", "subtract", "input", "oneOf"], branches)
      c = consumer(document: doc)

      for args <- [%{"left" => 11, "right" => 2}, %{"left" => 10, "right" => 3}] do
        assert {:error, _} = ConsumedThing.invoke_action(c, "subtract", args, context())
      end

      refute_received :connected
      assert {:ok, _} = ConsumedThing.invoke_action(c, "subtract", @v["input"], context())
      assert_received {:call, _, _}
    end

    test "a Good reply outside the output DataSchema has unknown effect and no retry" do
      reply = @v["outside_output"]

      assert {:error, %{code: :invalid_response, effect: :unknown}} =
               Interactions.output(@bound, reply)

      c = consumer(reply: {:ok, reply})
      assert {:error, error} = ConsumedThing.invoke_action(c, "subtract", @v["input"], context())
      refute inspect(error) =~ "difference"
      assert_received :connected
      assert_received {:call, _, _}
      assert_received :closed
      refute_received :connected
      refute_received {:call, _, _}
    end
  end

  defp check_operand(type, constraints, positive, negative) do
    kind = %{
      "Int32" => "integer",
      "UInt32" => "integer",
      "Boolean" => "boolean",
      "Double" => "number"
    }

    schema = Map.put(constraints, "type", Map.fetch!(kind, type))
    doc = put_in(@td, ["actions", "subtract", "input", "properties", "left"], schema)
    action = %{@action | inputs: [{"left", type}, {"right", "Int32"}]}
    c = consumer(document: doc, action_route: action)
    call = &ConsumedThing.invoke_action(c, "subtract", %{"left" => &1, "right" => 3}, context())

    for value <- negative do
      assert {:error, _} = call.(value)
      refute_received :connected
      refute_received {:call, _, _}
    end

    for value <- positive do
      assert {:ok, _} = call.(value)
      assert_received :connected
      assert_received {:call, %{value: %{arguments: [%{type: ^type, value: ^value}, _]}}, _}
      assert_received :closed
    end
  end

  test "WOP08-T3 no retry after a malformed result or lost reply" do
    for reply <- [
          {:ok, %{}},
          {:ok, Map.put(@v["reply"], "input_argument_statuses", [0, 0x80000000])},
          {:ok, Map.put(@v["reply"], "outputs", [])},
          {:error, OPCUA.Error.new(:connection_failed)}
        ] do
      assert {:error, _} =
               ConsumedThing.invoke_action(
                 consumer(reply: reply),
                 "subtract",
                 @v["input"],
                 context()
               )

      assert_received {:call, _, _}
      refute_received {:call, _, _}
      assert_received :closed
    end
  end

  defp start_event(opts \\ []) do
    assert {:ok, spec} =
             ConsumedThing.event_subscription_child_spec(consumer(opts), "alarm", context(),
               id: :alarm,
               receiver: self(),
               restart: :temporary
             )

    owner = start_supervised!(spec)

    assert_receive {:opened, relay, ref,
                    %{capability: "events@1", queue_size: 16, sampling_interval_ms: 0}},
                   500

    {owner, relay, ref}
  end

  test "WOP08-T4 Event has typed fields, ordered positions and exact deletion" do
    {owner, relay, ref} = start_event()

    for pos <- [0, 1] do
      send(relay, {:wotex_opcua, ref, {:ok, @v["event"], Map.put(@metadata, "position", pos)}})
      assert_receive {:wotex_runtime, :alarm, {:ok, event, %{position: ^pos}}}, 500
      assert event["EventId"] == <<0, 1, 2>>
      assert event["SourceNode"].identifier == 100
      assert event["Time"] == 123_456_789
      assert event["Message"]["locale"] == nil
    end

    assert :ok = Subscription.stop(owner)
    assert_receive {:unsubscribed, ^ref}
    assert_receive :closed
  end

  test "WOP08-T5 a refused filter closes the Session without exposing data" do
    {_, _, _} = start_event(admission: :reject_filter)
    assert_receive :closed, 500
    assert_receive {:wotex_runtime, :alarm, {:error, %{code: :transport_subscribe_failed}}}, 500
    refute_received {:wotex_runtime, :alarm, {:ok, _, _}}
    refute_received {:unsubscribed, _}
  end

  test "WOP08-T5 one early Event binds to the owner, a repeated position retires the stream" do
    {owner, relay, ref} = start_event(admission: {:early, @v["event"], @metadata})
    assert_receive {:wotex_runtime, :alarm, {:ok, _, %{position: 0}}}, 500
    monitor = Process.monitor(owner)
    send(relay, {:wotex_opcua, ref, {:ok, @v["event"], @metadata}})
    assert_receive {:unsubscribed, ^ref}, 500
    assert_receive {:wotex_runtime, :alarm, {:status, :session_lost}}, 500
    assert_receive {:DOWN, ^monitor, :process, ^owner, _}, 500
    send(relay, {:wotex_opcua, ref, {:ok, @v["event"], Map.put(@metadata, "sequence", 2)}})
    refute_received {:wotex_runtime, :alarm, {:ok, _, _}}
  end

  test "WOP08-T5 the smaller owner bound ends delivery before a second queued Event" do
    {owner, relay, ref} = start_event(max_queue_length: 1)
    :ok = :sys.suspend(owner)

    try do
      for pos <- [0, 1] do
        send(relay, {:wotex_opcua, ref, {:ok, @v["event"], Map.put(@metadata, "position", pos)}})
      end

      assert_receive {:unsubscribed, ^ref}, 500
      assert_receive :closed, 500
    after
      :sys.resume(owner)
    end

    assert_receive {:wotex_runtime, :alarm, {:ok, _, %{position: 0}}}, 500
    assert_receive {:wotex_runtime, :alarm, {:status, :session_lost}}, 500
    refute_received {:wotex_runtime, :alarm, {:ok, _, _}}
  end

  test "WOP08-T5 reject overflow, invalid types, changed namespaces and gaps" do
    for {field, bad} <- [
          {"EventType", "ns=0;i=3035"},
          {"SourceNode", "ns=3;i=1"},
          {"Severity", 0},
          {"EventId", ""},
          {"Time", 1.0}
        ] do
      assert {:error, _} = Events.project(Map.put(@v["event"], field, bad), @metadata, @ns)
    end

    {_, relay, ref} = start_event()
    send(relay, {:wotex_opcua, ref, {:ok, @v["event"], @metadata}})
    assert_receive {:wotex_runtime, :alarm, {:ok, _, _}}, 500
    send(relay, {:wotex_opcua, ref, {:ok, @v["event"], Map.put(@metadata, "sequence", 3)}})
    assert_receive {:unsubscribed, ^ref}, 500
    assert_receive :closed
    refute_received {:wotex_runtime, :alarm, {:ok, _, _}}
  end
end
