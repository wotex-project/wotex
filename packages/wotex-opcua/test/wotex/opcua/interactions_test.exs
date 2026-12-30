Code.require_file("../../support/interaction_client.ex", __DIR__)

defmodule Wotex.OPCUA.InteractionsTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.{OPCUA, ThingDescription}
  alias Wotex.OPCUA.{Events, InteractionClient, Interactions, TestNosecCredentials, Transport}
  alias Wotex.Runtime.{ConsumedThing, Context, Subscription}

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
    assert {:ok, td} = ThingDescription.from_map(@td)
    assert {:ok, profile} = OPCUA.profile(:interactions)
    assert {:ok, config} = Interactions.new(td, [@action, @event])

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
      assert {:error, _} = Interactions.input(@action.inputs, bad)
    end

    assert {:error, _} = Interactions.new(:bad, [])
    assert {:error, _} = Interactions.route(%{}, %{})
    assert {:error, _} = Interactions.verify(%{}, @action)

    assert {:ok, nil, _} =
             Interactions.output(
               %{inputs: [], outputs: []},
               %{"status" => 0, "outputs" => [], "input_argument_statuses" => []}
             )

    assert {:error, _} = Interactions.output(@action, Map.put(@v["reply"], "outputs", [%{}]))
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
    assert {:ok, []} = Interactions.input([], nil)

    for {type, bad} <- [{"Boolean", 1}, {"Int32", 2_147_483_648}, {"UInt32", -1}, {"Double", 1}] do
      assert {:error, _} = Interactions.input([{"v", type}], %{"v" => bad})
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
