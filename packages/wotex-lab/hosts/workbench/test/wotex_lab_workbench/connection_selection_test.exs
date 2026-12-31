defmodule WotexLabWorkbench.ConnectionSelectionTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias WotexLabWorkbench.{Canvas, Connections, ThingProperties}

  @binding %{"thing" => "thermostat", "affordance" => "temperature"}
  @draft Map.merge(@binding, %{"port" => "temperature", "revision" => "0"})
  @gesture %{
    "source" => "thing-thermostat",
    "target" => "process-smart-room",
    "target_handle" => "temperature"
  }

  test "an exact match cannot move a Thing into the eligible prefix" do
    last = source("thermostat", 32)
    others = for i <- 1..31, do: source("other-#{i}", i)
    model = Connections.new([last])
    all = [last | others]

    assert Connections.new(all).bindings["temperature"] == nil
    assert {:error, %{code: :missing_connection}} = Connections.fetch(model, all, "temperature")
    assert {:error, %{code: :incompatible_connection}} = Connections.change(model, all, @draft)
    assert {:error, %{code: :incompatible_connection}} = Connections.gesture(model, all, @gesture)
    assert {:ok, %{"thing" => "other-1"}} = Connections.draft(model, all, "temperature")

    [first | rest] = others
    eligible = [last, %{first | consumable: false} | rest]
    assert {:ok, %{thing: "thermostat"}} = Connections.fetch(model, eligible, "temperature")
    assert {:ok, @draft} = Connections.gesture(model, eligible, @gesture)
  end

  test "a preferred Property has to be in the first 32 names before ranking" do
    thing = source("thermostat", 1)
    model = Connections.new([thing])
    extra = Map.new(1..32, fn n -> {"before-#{n}", property()} end)
    over = update_in(thing.document["properties"], &Map.merge(&1, extra))

    assert [] == ThingProperties.operations_for_node(over)
    refute Enum.any?(Connections.options([over], "temperature"), &(&1.affordance == "temperature"))
    assert {:error, %{code: :missing_connection}} = Connections.fetch(model, [over], "temperature")
    assert {:error, %{code: :incompatible_connection}} = Connections.change(model, [over], @draft)
    assert {:ok, %{"affordance" => "before-1"}} = Connections.gesture(model, [over], @gesture)

    within = update_in(over.document["properties"], &Map.delete(&1, "before-1"))
    assert ["read", "observe"] == ThingProperties.operations_for_node(within)
    assert [%{affordance: "temperature"} | _] = Connections.options([within], "temperature")
    assert {:ok, @draft} = Connections.draft(model, [within], "temperature")
  end

  test "each use rechecks the current unit, Forms and consumption flag" do
    thing = source("thermostat", 1)
    model = Connections.new([thing])

    for changed <- [
          put_in(thing.document["properties"]["temperature"]["unit"], "W"),
          put_in(thing.document["properties"]["temperature"]["forms"], []),
          put_in(thing.document["properties"]["temperature"]["forms"], [%{"op" => "readproperty"}]),
          %{thing | consumable: false}
        ] do
      assert {:error, %{code: :missing_connection}} =
               Connections.fetch(model, [changed], "temperature")

      assert [] = Connections.edges(model, [changed], %{})

      assert {:error, %{code: :incompatible_connection}} =
               Connections.change(model, [changed], @draft)

      assert {:ok, %{"thing" => "", "affordance" => ""}} =
               Connections.draft(model, [changed], "temperature")

      assert {:ok, %{unit: "Cel"}} = Connections.fetch(model, [thing], "temperature")
    end
  end

  test "sorting selects the first eligible match even with duplicate local labels" do
    first = source("thermostat", 1)
    last = source("thermostat", 2)
    model = Connections.new([first])
    assert {:ok, %{thing_id: id}} = Connections.fetch(model, [last, first], "temperature")
    assert id == first.id

    assert {:ok, %{thing_id: id}} =
             Connections.fetch(model, [last, %{first | consumable: false}], "temperature")

    assert id == last.id
  end

  test "exact resolution inspects no unrelated Forms and inert rows keep their labels" do
    thing = source("thermostat", 1)
    model = Connections.new([thing])
    others = for i <- 2..31, do: source("other-#{i}", i)
    inert = %{thing | consumable: false}
    session = :trace.session_create(__MODULE__, self(), [])
    function = {Wotex.Form, :new, 2}

    try do
      assert 1 = :trace.function(session, function, true, [:call_count])

      assert [%{unit: "°C", name: "temperature", readable: false, observable: false}] =
               ThingProperties.rows(inert)

      assert [] = ThingProperties.operations_for_node(inert)
      assert [] = ThingProperties.operations_for_node(hd(others))
      assert {:call_count, 0} = :trace.info(session, function, :call_count)

      assert {:ok, %{thing: "thermostat"}} =
               Connections.fetch(model, [thing | others], "temperature")

      assert {:call_count, 1} = :trace.info(session, function, :call_count)

      assert %{"nodes" => nodes} = Canvas.props([thing | others], [], %{}, nil, model)
      assert length(nodes) == 32
      assert {:call_count, 3} = :trace.info(session, function, :call_count)
    after
      :trace.session_destroy(session)
    end
  end

  test "an exact lookup matches inspector controls without constructing the sibling rows" do
    properties = Map.new(1..33, fn n -> {"item-#{n + 100}", property()} end)
    thing = put_in(source("other", 1).document["properties"], properties)
    [first | _] = rows = ThingProperties.rows(thing)
    assert length(rows) == 32
    session = :trace.session_create(__MODULE__, self(), [])
    function = {Wotex.Form, :new, 2}

    try do
      assert 1 = :trace.function(session, function, true, [:call_count])
      assert is_nil(ThingProperties.find(thing, nil))
      assert is_nil(ThingProperties.find(thing, "item-133"))
      assert {:call_count, 0} = :trace.info(session, function, :call_count)
      assert ^first = ThingProperties.find(thing, first.name)
      assert {:call_count, 1} = :trace.info(session, function, :call_count)

      assert {:ok, _} =
               Connections.change(Connections.new([]), [thing], %{
                 @draft
                 | "thing" => thing.key,
                   "affordance" => first.name
               })

      assert {:call_count, 2} = :trace.info(session, function, :call_count)
    after
      :trace.session_destroy(session)
    end

    for source <- [thing, %{thing | consumable: false}] do
      for row <- ThingProperties.rows(source) do
        assert ^row = ThingProperties.find(source, row.name)
      end
    end
  end

  test "full choices inspect the Forms of each compatible schema within the same prefix" do
    thing = source("thermostat", 1)

    properties = %{
      "temperature" => property(),
      "also" => %{property() | "type" => "integer"},
      "wrong-type" => %{property() | "type" => "string"},
      "wrong-unit" => %{property() | "unit" => "W"},
      "unreadable" => put_in(property(), ["forms", Access.at(0), "op"], "writeproperty")
    }

    both = put_in(thing.document["properties"], properties)
    inert = %{both | consumable: false}
    assert [] == ThingProperties.readable(inert, fn _, _ -> true end)
    assert [] == ThingProperties.readable(both, fn _, _ -> false end)
    assert [{name, schema}] = ThingProperties.readable(both, fn n, _ -> n == "also" end)
    assert name == "also"
    assert schema == properties["also"]

    assert [%{affordance: "temperature"}, %{affordance: "also"}] =
             Connections.options([inert, both], "temperature")

    assert [%{affordance: "wrong-unit"}] = Connections.options([inert, both], "power")
  end

  test "only an explicit consumable flag enables controls" do
    thing = source("thermostat", 1)
    model = Connections.new([thing])
    missing = Map.delete(thing, :consumable)

    for inert <- [
          missing | Enum.map([false, nil, 1, :yes, "true", "false"], &%{thing | consumable: &1})
        ] do
      assert [%{readable: false, observable: false} = row] = ThingProperties.rows(inert)
      assert ^row = ThingProperties.find(inert, "temperature")
      assert [] = ThingProperties.operations_for_node(inert)
      assert [] = ThingProperties.readable(inert, fn _, _ -> true end)
      assert [] = Connections.options([inert], "temperature")

      assert {:error, %{code: :missing_connection}} =
               Connections.fetch(model, [inert], "temperature")
    end
  end

  defp source(key, ordinal) do
    %{
      id: "urn:example:source:#{100 + ordinal}",
      title: "Test sensor",
      key: key,
      consumable: true,
      transport: "sample",
      document: %{"properties" => %{"temperature" => property()}},
      stats: %{handler_calls: 0, rejected: 0, subscriptions: 0}
    }
  end

  defp property do
    %{
      "type" => "number",
      "unit" => "Cel",
      "observable" => true,
      "forms" => [
        %{
          "href" => "https://example.test/temperature",
          "op" => ~w(readproperty observeproperty unobserveproperty)
        }
      ]
    }
  end
end
