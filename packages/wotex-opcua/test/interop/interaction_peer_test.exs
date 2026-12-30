defmodule Wotex.OPCUA.InteractionPeerTest do
  @moduledoc false

  @behaviour Wotex.Runtime.Credentials

  use ExUnit.Case, async: false

  alias Wotex.OPCUA
  alias Wotex.OPCUA.{Address, Interactions, Open62541, Transport}
  alias Wotex.Runtime.{ConsumedThing, Context, Subscription}

  @moduletag :interop

  @impl Wotex.Runtime.Credentials
  def resolve(%{names: ["none"], definitions: %{"none" => %{"scheme" => "nosec"}}}, _, _, _),
    do: {:ok, nil}

  def resolve(_, _, _, _), do: {:error, :unsupported_security}

  setup do
    peer = Jason.decode!(File.read!(System.fetch_env!("WOTEX_OPCUA_RUST_CONFIG")))
    options = connection(peer)
    baseline = workers()
    {:ok, observer} = OPCUA.connect(options)
    assert length(workers()) == length(baseline) + 1

    on_exit(fn ->
      OPCUA.disconnect(observer)
      assert eventually(fn -> workers() == baseline end)
    end)

    assert {:ok, %{"value" => %{"value" => namespaces}}} =
             OPCUA.send(observer, %{type: :read, node_id: "i=2255"})

    index = Enum.find_index(namespaces, &(&1 == peer["namespace_uri"]))
    assert is_integer(index) and index > 0
    node = &Address.to_string(%Address{namespace: index, kind: :string, identifier: &1})
    thing = consumer(peer, options, node, %{index => peer["namespace_uri"]})
    {:ok, ctx} = Context.new(request_id: "interaction")
    state = %{thing: thing, context: ctx, session: observer, node: node}
    assert eventually(fn -> resources(state) == [0, 0] end)
    state
  end

  test "WOP08-T2 T4 T7 the Rust peer publishes both Events in order and counts calls", state do
    before = count(state)
    owner = subscribe(state, :ordered)
    assert eventually(fn -> resources(state) == [1, 1] end)

    assert {:ok, %{"status" => 0}} =
             OPCUA.send(state.session, %{
               type: :write,
               node_id: state.node.("value"),
               value: %{type: "Double", value: 41.5}
             })

    refute_receive {:wotex_runtime, :ordered, _}, 550

    assert {:ok, %{payload: %{"difference" => 8}, request_id: "interaction"}} =
             invoke(state, 11, 3)

    assert_receive {:wotex_runtime, :ordered, {:ok, first, %{sequence: sequence, position: 0}}},
                   3000

    assert_receive {:wotex_runtime, :ordered, {:ok, second, %{sequence: ^sequence, position: 1}}},
                   3000

    {:ok, source} = Address.new(state.node.("fixture"))
    {:ok, type} = Address.new("i=2041")

    for {event, index} <- Enum.with_index([first, second]) do
      assert event == %{
               "EventId" => <<before + 1::32, index>>,
               "EventType" => type,
               "SourceNode" => source,
               "Time" => 132_541_920_000_000_001 + index,
               "Message" => %{"locale" => "en", "text" => "difference 8"},
               "Severity" => 700 + index
             }
    end

    assert :ok = Subscription.stop(owner)
    assert resources(state) == [0, 0]
    assert {:error, _} = invoke(state, 1.5, 1)
    assert {:error, _} = invoke(state, 2_147_483_648, 1)
    assert {:error, _} = invoke(state, 101, 3)
    assert count(state) == before + 1
    assert {:error, _} = invoke(state, -2_147_483_648, 1)
    assert count(state) == before + 2

    assert {:error, _} = invoke(state, 12, 3)
    assert count(state) == before + 3
    assert resources(state) == [0, 0]
  end

  test "WOP08-T3 the Rust server enters a Method once when the reply misses the deadline", state do
    before = count(state)

    {:ok, ctx} =
      Context.new(request_id: "lost", deadline: System.monotonic_time(:millisecond) + 1500)

    assert {:error, error} = ConsumedThing.invoke_action(state.thing, "withhold", nil, ctx)
    assert error.class == :permanent
    refute inspect(error) =~ "client.key"
    assert count(state) == before + 1
    assert resources(state) == [0, 0]
  end

  test "WOP08-T6 cancellations, receiver loss and owner death retire distinct items", state do
    a = subscribe(state, :first)
    receiver = spawn_link(fn -> Process.sleep(:infinity) end)
    b = subscribe(state, :second, receiver)
    assert eventually(fn -> resources(state) == [2, 2] end)
    assert length(workers()) == 3
    assert :ok = Subscription.stop(a)
    assert resources(state) == [1, 1]
    Process.unlink(receiver)
    Process.exit(receiver, :kill)
    assert eventually(fn -> not Process.alive?(b) and resources(state) == [0, 0] end)
    c = subscribe(state, :third)
    assert eventually(fn -> resources(state) == [1, 1] end)
    Process.exit(c, :kill)
    assert eventually(fn -> resources(state) == [0, 0] end)
    replacement = subscribe(state, :replacement)
    assert eventually(fn -> resources(state) == [1, 1] end)
    assert {:error, %{code: :subscription_not_running}} = Subscription.stop(c)
    assert resources(state) == [1, 1]
    assert {:ok, _} = invoke(state, 5, 3)
    assert_receive {:wotex_runtime, :replacement, {:ok, _, %{position: 0}}}, 3000
    assert_receive {:wotex_runtime, :replacement, {:ok, _, %{position: 1}}}, 3000
    for id <- [:first, :second, :third], do: refute_received({:wotex_runtime, ^id, {:ok, _, _}})
    assert :ok = Subscription.stop(replacement)
    assert resources(state) == [0, 0]
  end

  defp workers do
    guardian = String.to_charlist(System.fetch_env!("WOTEX_OPCUA_NATIVE_GUARDIAN"))
    Enum.filter(Port.list(), &(Port.info(&1, :name) == {:name, guardian}))
  end

  defp count(state) do
    [value] = observe(state, "interaction_count")
    value
  end

  defp resources(state), do: observe(state, "resources")

  defp observe(state, method) do
    assert {:ok, %{"outputs" => outputs}} =
             OPCUA.send(state.session, %{
               type: :call,
               node_id: state.node.(method),
               value: %{object_id: state.node.("fixture"), arguments: []}
             })

    Enum.map(outputs, &Map.fetch!(&1, "value"))
  end

  defp invoke(state, left, right) do
    input = Map.new([{"right", right}, {"left", left}])
    ConsumedThing.invoke_action(state.thing, "subtract", input, state.context)
  end

  defp subscribe(state, id, receiver \\ self()) do
    {:ok, spec} =
      ConsumedThing.event_subscription_child_spec(state.thing, "alarm", state.context,
        id: id,
        receiver: receiver,
        restart: :temporary
      )

    start_supervised!(spec, id: id)
  end

  defp eventually(check, attempts \\ 100) do
    cond do
      check.() ->
        true

      attempts == 0 ->
        false

      true ->
        Process.sleep(50)
        eventually(check, attempts - 1)
    end
  end

  defp consumer(peer, options, node, ns) do
    {:ok, profile} = OPCUA.profile(:interactions)
    href = &(peer["endpoint"] <> "?id=" <> URI.encode_www_form(node.(&1)))
    owner = node.("fixture")

    raw =
      :wotex_opcua
      |> :code.priv_dir()
      |> Path.join("fixtures/interactions/thing.json")
      |> File.read!()
      |> Jason.decode!()

    details = fn name ->
      %{"uav:componentOf" => [owner], "forms" => [%{"href" => href.(name), "op" => "invokeaction"}]}
    end

    doc =
      raw
      |> update_in(["actions", "subtract"], &Map.merge(&1, details.("subtract")))
      |> put_in(["actions", "withhold"], details.("withhold"))
      |> put_in(["events", "alarm", "forms"], [
        %{"href" => href.("fixture"), "op" => ["subscribeevent", "unsubscribeevent"]}
      ])

    assert {:ok, td} = Wotex.ThingDescription.from_map(doc)

    assert {:ok, routes} =
             Interactions.new(td, [
               %{
                 kind: :action,
                 name: "subtract",
                 href: href.("subtract"),
                 namespaces: ns,
                 object_id: owner,
                 inputs: [{"left", "Int32"}, {"right", "Int32"}],
                 outputs: [{"difference", "Int32"}]
               },
               %{
                 kind: :action,
                 name: "withhold",
                 href: href.("withhold"),
                 namespaces: ns,
                 object_id: owner,
                 inputs: [],
                 outputs: []
               },
               %{kind: :event, name: "alarm", href: href.("fixture"), namespaces: ns}
             ])

    config = options ++ [target: peer["endpoint"], interactions: routes]

    {:ok, thing} =
      ConsumedThing.new(td,
        profiles: [profile],
        transports: %{opcua_interactions: {Transport, config}},
        credentials: {__MODULE__, nil}
      )

    thing
  end

  defp connection(peer) do
    directory = Path.dirname(System.fetch_env!("WOTEX_OPCUA_INTEROP_CONFIG"))
    executable = System.fetch_env!("WOTEX_OPCUA_NATIVE_EXECUTABLE")
    guardian = System.fetch_env!("WOTEX_OPCUA_NATIVE_GUARDIAN")
    digest = fn path -> Base.encode16(:crypto.hash(:sha256, File.read!(path)), case: :lower) end

    [
      client: Open62541,
      executable: executable,
      executable_digest: digest.(executable),
      guardian: guardian,
      guardian_digest: digest.(guardian),
      endpoint: peer["endpoint"],
      security_policy: :basic256sha256,
      security_mode: :sign_and_encrypt,
      client_uri: "urn:wotex:fixture:client",
      server_uri: "urn:wotex:fixture:server",
      certificate: Path.join(directory, "client.der"),
      private_key: Path.join(directory, "client.key.der"),
      server_certificate: Path.join(directory, "server.der"),
      trust_certificate: Path.join(directory, "ca.der"),
      crl: Path.join(directory, "clean.crl"),
      authentication: %{type: :anonymous}
    ]
  end
end
