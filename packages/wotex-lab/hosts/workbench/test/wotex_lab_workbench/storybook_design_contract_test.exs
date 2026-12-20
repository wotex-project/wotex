defmodule WotexLabWorkbench.Storybook.DesignContractTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Lab.Island.{CanonicalJSON, Snapshot}
  alias WotexLabWorkbench.Storybook.DesignContract

  @moduletag :tmp_dir

  test "every live fixture retains the generated payload and canonical digest" do
    catalogue =
      :wotex_lab_workbench
      |> Application.app_dir("priv/seeds/islands.json")
      |> File.read!()
      |> JSON.decode!()

    for {id, component} <- [
          {"reporting-chart", "chart"},
          {"data-grid", "data-grid"},
          {"navigation-tabs", "tabs"}
        ] do
      assert {:ok, snapshot} = DesignContract.fixture(id)
      assert snapshot.component == component
      assert snapshot.payload == catalogue[component]["connected"]
      assert {:ok, expected} = Snapshot.new(component, "storybook--#{id}", snapshot.payload)
      assert snapshot.payload_digest == expected.payload_digest
    end
  end

  test "all review states carry the seed snapshot, local state and canonical digest" do
    assert {:ok, rows} = DesignContract.review_examples()

    assert Enum.map(rows, & &1["id"]) ==
             ~w(review-loading review-empty review-denied review-stale review-disconnected
         review-reconnecting review-invalid review-pending review-unknown review-accepted)

    for %{"digest" => digest, "payload" => payload} <- rows do
      assert {:ok, ^digest} = CanonicalJSON.digest(payload)
      assert payload["local"] == %{"draft" => "", "details" => false}
    end
  end

  test "review examples refuse partial, reordered or malformed states as a unit", %{tmp_dir: root} do
    path = Path.join(root, "examples.json")
    assert {:ok, [loading, empty, denied | rest] = rows} = DesignContract.review_examples()

    bad = [
      nil,
      [],
      %{},
      Map.put(denied, "more", true),
      %{denied | "digest" => "x"},
      %{denied | "payload" => ["missing"]}
    ]

    updated =
      for {keys, value} <- [
            {["local", "details"], true},
            {["snapshot", "extra"], "x"},
            {["snapshot", "command"], "approval-7"},
            {["snapshot", "connected"], false},
            {["snapshot", "message"], String.duplicate("x", 129)},
            {["snapshot", "proposal"], %{}},
            {["snapshot", "proposal", "action"], 0}
          ] do
        payload = put_in(denied["payload"], keys, value)
        {:ok, digest} = CanonicalJSON.digest(payload)
        %{denied | "payload" => payload, "digest" => digest}
      end

    for replacement <- [
          Enum.reverse(rows),
          tl(rows),
          [loading | rows]
          | Enum.map(bad ++ updated, &[loading, empty, &1 | rest])
        ] do
      File.write!(path, JSON.encode!(%{"review" => %{"States" => replacement}}))
      assert {:error, :invalid_story_fixture} = DesignContract.review_examples(path)
    end

    duplicate = ~s({"review":{},"review":{"States":#{JSON.encode!(rows)}}})
    File.write!(path, duplicate)
    assert {:error, :invalid_story_fixture} = DesignContract.review_examples(path)
    File.rm!(path)
    File.ln_s!(Application.app_dir(:wotex_lab_workbench, "priv/seeds/components.json"), path)
    assert {:error, :invalid_story_fixture} = DesignContract.review_examples(path)
  end

  test "unknown, missing, malformed, oversized and symbolic fixtures have no substitute", %{
    tmp_dir: root
  } do
    path = Path.join(root, "islands.json")
    assert {:error, :invalid_story_fixture} = DesignContract.fixture("unknown")
    assert {:error, :invalid_story_fixture} = DesignContract.fixture("reporting-chart", path)

    for bytes <- [
          "not JSON",
          "[]",
          "{}",
          ~s({"chart":[]}),
          ~s({"chart":{"connected":{}}}),
          String.duplicate(" ", 65_537)
        ] do
      File.write!(path, bytes)
      assert {:error, :invalid_story_fixture} = DesignContract.fixture("reporting-chart", path)
    end

    target = Application.app_dir(:wotex_lab_workbench, "priv/seeds/islands.json")
    File.rm!(path)
    File.ln_s!(target, path)
    assert {:error, :invalid_story_fixture} = DesignContract.fixture("reporting-chart", path)
    assert {:error, :invalid_story_fixture} = DesignContract.fixture("reporting-chart", root)
  end
end
