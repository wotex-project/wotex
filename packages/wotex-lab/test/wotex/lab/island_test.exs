defmodule Wotex.Lab.IslandTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Lab.Island.{CanonicalJSON, Component, Encoder, Event, Snapshot}

  @fixture Path.expand("../../../hosts/workbench/test/support/island_protocol.json", __DIR__)

  test "canonical bytes and digests match the shared browser vectors" do
    for vector <- JSON.decode!(File.read!(@fixture))["canonical"] do
      assert {:ok, bytes} = CanonicalJSON.encode(vector["value"])
      assert bytes == vector["canonical"], vector["id"]
      assert CanonicalJSON.digest(vector["value"]) == {:ok, vector["digest"]}
    end

    for key <- [123, {"tuple"}, ["list"], %{}] do
      assert {:error, :invalid_island_json_key} = CanonicalJSON.encode(%{key => 1})
    end

    assert {:error, :invalid_island_json} = CanonicalJSON.encode([1 | :improper])

    assert {:error, {:island_limit, :string_bytes, 3, 8192}} =
             CanonicalJSON.encode(<<0xED, 0xA0, 0x80>>)
  end

  test "patches apply escaped pointers and array edits before committing the next digest" do
    fixture = JSON.decode!(File.read!(@fixture))["transition"]

    assert {:ok, base} =
             Snapshot.new(fixture["component"], fixture["instance_id"], fixture["payload"])

    assert {:ok, patch} = Snapshot.patch(base, fixture["next_payload"], "1", fixture["operations"])
    assert {:ok, encoded} = Snapshot.encode(base)
    assert JSON.decode!(encoded) == fixture["snapshot"]
    assert patch == fixture["patch"]
    assert {:ok, digest} = CanonicalJSON.digest(fixture["next_payload"])
    assert patch["payload_digest"] == digest
    assert patch["base_revision"] == "0"

    row = %{"key" => "row-1", "values" => %{}}
    next = put_in(base.payload, ["rows"], [row])

    assert {:ok, _} =
             Snapshot.patch(base, next, "1", [
               %{"op" => "replace", "path" => "/rows/0", "value" => row}
             ])

    empty = put_in(base.payload, ["rows"], [])
    assert {:ok, _} = Snapshot.patch(base, empty, "1", [%{"op" => "remove", "path" => "/rows/0"}])
    assert {:ok, _} = Snapshot.patch(base, base.payload, "1", [])
    assert {:error, :invalid_island_patch} = Snapshot.patch(base, next, "1", [])
    assert {:error, :invalid_island_patch} = Snapshot.patch(base, next, "0", fixture["operations"])
    assert {:error, :invalid_island_patch} = Snapshot.patch(base, next, "2", fixture["operations"])

    assert {:error, :invalid_island_patch_base} =
             Snapshot.patch(%{base | payload_digest: "invalid"}, next, "1", [])

    assert {:error, :invalid_island_snapshot_options} = Snapshot.new("tabs", "tabs", %{}, :invalid)
    assert {:error, :invalid_island_snapshot_options} = Snapshot.new("tabs", "tabs", %{}, [1])
  end

  test "patches reject malformed, nonexistent and ambiguous paths without changing the base" do
    fixture = JSON.decode!(File.read!(@fixture))["transition"]

    assert {:ok, base} =
             Snapshot.new(fixture["component"], fixture["instance_id"], fixture["payload"])

    paths = [
      "/rows/01",
      "/rows/1e0",
      "/rows/+0",
      "/rows/-1",
      "/rows/0.0",
      "/rows/0x0",
      "/rows/1",
      "/rows/-",
      "/rows/99/values",
      "/rows/01/values",
      "/rows/0/missing/child",
      "/rows/0/key/child",
      "/rows/0/values/missing",
      "/rows/0/values/~2",
      "/rows/0/values/~",
      "/rows/0/constructor",
      "/rows/0/__proto__",
      "/rows/0/prototype",
      "/unknown",
      "/",
      ""
    ]

    operations =
      Enum.map(paths, &%{"op" => "remove", "path" => &1}) ++
        [
          %{"op" => "add", "path" => "/rows/2", "value" => %{}},
          %{"op" => "replace", "path" => "/rows/1", "value" => %{}},
          %{"op" => "remove", "path" => "/rows/0", "value" => nil},
          %{"op" => "add", "path" => "/rows/0"},
          %{"op" => "replace", "path" => "/label", "value" => "Readings", "extra" => true},
          %{"op" => "move", "path" => "/rows/0"},
          nil
        ]

    for operation <- operations do
      assert {:error, :invalid_island_patch_operation} =
               Snapshot.patch(base, base.payload, "1", [operation]),
             inspect(operation)
    end

    assert base.payload == fixture["payload"]
  end

  test "canonical JSON covers numeric forms and rejects ambiguous or unsafe input" do
    assert {:ok, ~s({"decimal":1.25,"large":10000000000,"negative":-2.5,"tiny":1e-7,"zero":0})} =
             CanonicalJSON.encode(%{
               "decimal" => 1.25,
               "large" => 1.0e10,
               "negative" => -2.5,
               "tiny" => 1.0e-7,
               "zero" => -0.0
             })

    assert {:error, :invalid_island_number} = CanonicalJSON.encode(1.0e21)
    assert {:ok, digest} = CanonicalJSON.digest(%{"stable" => [nil, true, false, 7]})
    assert digest =~ ~r/\A[0-9a-f]{64}\z/

    assert {:error, :duplicate_island_json_key} =
             CanonicalJSON.encode(%{:duplicate => 1, "duplicate" => 2})

    assert {:error, :secret_or_invalid_island_field} =
             CanonicalJSON.encode(%{"access_token" => "not-admitted"})

    assert {:error, {:island_limit, :string_bytes, 8_193, 8_192}} =
             CanonicalJSON.encode(String.duplicate("x", 8_193))

    assert {:error, :invalid_island_json} = CanonicalJSON.encode(9_007_199_254_740_992)
    assert {:error, :invalid_island_json} = CanonicalJSON.encode(Date.utc_today())

    too_deep = Enum.reduce(1..18, nil, fn _, nested -> [nested] end)
    assert {:error, {:island_limit, :depth, 17, 16}} = CanonicalJSON.encode(too_deep)
  end

  test "the registry admits only the four Lab components" do
    assert Enum.map(Component.all(), & &1["id"]) == ["canvas", "chart", "data-grid", "tabs"]
    assert Component.digest() =~ ~r/\Asha256:[0-9a-f]{64}\z/
    assert {:ok, %{"story_id" => "reporting-chart"}} = Component.fetch("chart")
    assert :error = Component.fetch("unknown")
  end

  test "canvas restoration selection must name a current graph subject" do
    node = %{
      "id" => "thing-one",
      "kind" => "thing",
      "title" => "Thing",
      "identity" => "urn:test:one",
      "value" => "—",
      "unit" => "",
      "status" => "Not read",
      "detail" => "",
      "x" => 0,
      "y" => 0
    }

    props = %{"label" => "Things", "nodes" => [node], "edges" => [], "selection" => "thing-one"}
    assert {:ok, ^props} = Encoder.encode("canvas", props)

    assert {:error, :invalid_island_prop} =
             Encoder.encode("canvas", %{props | "selection" => "foreign"})

    assert {:ok, snapshot} =
             Snapshot.new("canvas", "session-one--canvas", props,
               capabilities: ["open_documentation"]
             )

    assert "open_documentation" in snapshot.capabilities
  end

  test "snapshots are canonical, bounded and reject secret-bearing or unknown props" do
    props = %{
      "label" => "Thing details",
      "tabs" => [%{"id" => "properties", "label" => "Properties", "content" => "Three values"}],
      "selected" => "properties"
    }

    assert {:ok, snapshot} =
             Snapshot.new("tabs", "session-one--tabs", props,
               revision: "7",
               capabilities: ["select"]
             )

    assert snapshot.schema == "wotex-lab-island/v1"
    assert snapshot.revision == "7"
    assert {:ok, encoded} = Snapshot.encode_inline(snapshot)
    assert byte_size(encoded) < 32 * 1_024
    assert {:ok, canonical} = Snapshot.encode(snapshot)

    assert canonical ==
             IO.iodata_to_binary(CanonicalJSON.encode(Map.from_struct(snapshot)) |> elem(1))

    assert {:error, :unknown_island_prop} = Encoder.encode("tabs", Map.put(props, "caller", true))

    assert {:error, :secret_or_invalid_island_field} =
             Encoder.encode(
               "tabs",
               put_in(props, ["tabs", Access.at(0), "access_token"], "secret")
             )
  end

  test "events and patches enforce identities, schemas and effectful command ids" do
    assert {:ok, event} =
             Event.validate("tabs", "session-one--tabs", %{
               "schema" => "wotex-lab-island-event/v1",
               "component" => "tabs",
               "instance_id" => "session-one--tabs",
               "client_revision" => "4",
               "event" => "select",
               "payload" => %{"id" => "things"}
             })

    assert event["payload"] == %{"id" => "things"}

    grid = %{
      "label" => "Things",
      "columns" => [%{"key" => "name", "label" => "Thing"}],
      "rows" => []
    }

    assert {:ok, snapshot} = Snapshot.new("data-grid", "session-one--grid", grid)

    assert {:ok, patch} =
             Snapshot.patch(snapshot, grid, "1", [
               %{"op" => "replace", "path" => "/rows", "value" => []}
             ])

    assert patch["base_revision"] == "0"

    refute match?(
             {:ok, _},
             Event.validate("data-grid", "session-one--grid", %{
               "schema" => "wotex-lab-island-event/v1",
               "component" => "data-grid",
               "instance_id" => "session-one--grid",
               "client_revision" => "0",
               "event" => "activate",
               "payload" => %{"key" => "thing-one"}
             })
           )
  end

  test "the encoder names what is wrong with the values" do
    grid = [label: "Things", columns: [], rows: []]
    encoded = %{"label" => "Things", "columns" => [], "rows" => []}

    assert Encoder.encode("data-grid", grid) == {:ok, encoded}
    assert Encoder.encode("data-grid", Map.new(grid)) == {:ok, encoded}

    for {component, props, error} <- [
          {"unknown", %{}, {:unregistered_island_component, "unknown"}},
          {"data-grid", [1], {:invalid_island_props, "data-grid"}},
          {"data-grid", nil, {:invalid_island_props, "data-grid"}},
          {:"data-grid", %{}, {:invalid_island_props, :"data-grid"}},
          {"data-grid", ~D[2026-01-01], {:invalid_island_props, "data-grid"}},
          {"data-grid", %{:label => "a", "label" => "b"}, :duplicate_island_prop},
          {"data-grid", Map.put(encoded, "other", 1), :unknown_island_prop},
          {"data-grid", Map.put(encoded, {:a, 1}, 1), :unknown_island_prop},
          {"data-grid", Map.delete(encoded, "rows"), :missing_island_prop},
          {"data-grid", %{encoded | "rows" => %{}}, :invalid_island_prop},
          {"data-grid", %{encoded | "label" => <<255>>}, :invalid_island_prop},
          {"data-grid", %{encoded | "label" => 1}, :invalid_island_prop}
        ] do
      assert Encoder.encode(component, props) == {:error, error}
    end
  end

  test "an event with one wrong field is refused" do
    event = %{
      "schema" => "wotex-lab-island-event/v1",
      "component" => "tabs",
      "instance_id" => "session-one--tabs",
      "client_revision" => "4",
      "event" => "select",
      "payload" => %{"id" => "things"}
    }

    assert {:ok, %{"command_id" => nil}} = Event.validate("tabs", "session-one--tabs", event)

    assert {:ok, %{"command_id" => "one"}} =
             Event.validate("tabs", "session-one--tabs", Map.put(event, "command_id", "one"))

    wrong = [
      Map.delete(event, "schema"),
      Map.put(event, "extra", 1),
      %{event | "schema" => "v2"},
      %{event | "component" => "canvas"},
      %{event | "instance_id" => "session-two--tabs"},
      %{event | "client_revision" => "04"},
      %{event | "client_revision" => 4},
      %{event | "event" => "delete"},
      %{event | "event" => nil},
      %{event | "payload" => %{}},
      %{event | "payload" => %{"id" => "things", "more" => 1}},
      %{event | "payload" => []},
      %{event | "payload" => %{"id" => String.duplicate("x", 33_000)}},
      Map.put(event, "command_id", "not valid"),
      Map.put(event, "command_id", String.duplicate("x", 513)),
      ~D[2026-01-01],
      nil
    ]

    for event <- wrong do
      assert Event.validate("tabs", "session-one--tabs", event) ==
               {:error, :invalid_island_event}
    end

    assert Event.validate("unknown", "session-one--tabs", event) ==
             {:error, :invalid_island_event}
  end
end
