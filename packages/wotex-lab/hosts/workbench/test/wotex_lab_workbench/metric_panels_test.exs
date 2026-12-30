defmodule WotexLabWorkbench.MetricPanelsTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Lab.Error
  alias Wotex.Lab.Metrics.Catalogue
  alias WotexLabWorkbench.Observability.{Definitions, Panels}
  alias WotexLabWorkbench.Test.{Collector, CollectorDashboard}

  test "the external write allowlist covers precisely the catalogue and histogram components" do
    assert {:ok, %{unit: :rows}} = Catalogue.fetch(:nx_batch_rows)
    assert {:ok, %{unit: :count}} = Catalogue.fetch(:scenario_operations_total)
    assert {:ok, %{unit: :seconds}} = Catalogue.fetch(:nx_duration_seconds)

    names =
      Enum.flat_map(Catalogue.metrics(), fn
        %{name: name, type: :histogram} ->
          for suffix <- ~w(bucket count sum), do: name <> "_" <> suffix

        %{name: name} ->
          [name]
      end)

    expected = Collector.expected()
    assert Enum.sort(names) == expected["names"]
    template = File.read!("test/support/external_collector/prometheus.yml")

    assert template =~
             "regex: '#{expected["job"]};#{expected["instance"]};(#{Enum.join(expected["names"], "|")})'"
  end

  test "the import comparison rejects query, unit and datasource drift independently" do
    {:ok, template} = Panels.dashboard(["nx_batch_rows"])
    exported = Jason.decode!(Jason.encode!(template))
    source = "local-receiver"

    stored =
      template
      |> Jason.encode!()
      |> String.replace("${DS_PROMETHEUS}", source)
      |> Jason.decode!()

    assert CollectorDashboard.matches?(exported, stored, source)

    for path <- [
          ["targets", Access.at(0), "expr"],
          ["targets", Access.at(0), "datasource", "uid"],
          ["datasource", "uid"],
          ["fieldConfig", "defaults", "unit"],
          ["title"],
          ["id"]
        ] do
      mutated = put_in(stored, ["panels", Access.at(0) | path], "changed")
      refute CollectorDashboard.matches?(exported, mutated, source)
    end
  end

  test "every definition, descriptor and dashboard query comes from the same catalogue" do
    assert length(Panels.all()) == length(Catalogue.metrics())

    for {metric, definition, panel} <-
          Enum.zip([Catalogue.metrics(), Definitions.metrics(), Panels.all()]) do
      assert panel.name == metric.name
      assert panel.unit == metric.unit
      assert panel.scope == metric.scope
      assert panel.dimensions == metric.dimensions
      assert panel.buckets == metric.buckets
      assert definition.name == [String.to_existing_atom(metric.name)]
      assert definition.tags == panel.dimensions
      assert definition.reporter_options[:buckets] == panel.buckets
      assert definition.reporter_options[:scope] == panel.scope

      {:ok, dashboard} = Panels.dashboard([panel.id])
      [exported] = dashboard["panels"]
      assert hd(exported.targets).expr == panel.query
      assert exported.fieldConfig.defaults.noValue == "unavailable"
      assert exported.fieldConfig.defaults.custom.spanNulls == false
      refute panel.query =~ " or "
      refute panel.query =~ "avg("

      case metric.type do
        :histogram ->
          assert panel.query == "histogram_quantile(0.95, rate(#{metric.name}_bucket[5m]))"
          assert panel.display_unit == Atom.to_string(metric.unit)

        :counter ->
          assert panel.query == "rate(#{metric.name}[5m])"
          assert panel.display_unit == "#{metric.unit}/second"

        :gauge ->
          assert panel.query == metric.name
          assert panel.display_unit == Atom.to_string(metric.unit)
      end
    end
  end

  test "dashboard composition admits only bounded known IDs, never caller code" do
    for ids <- [
          [],
          %{},
          "nx_duration_seconds",
          [:nx_duration_seconds],
          ["__proto__"],
          ["${caller}"],
          ["nx_duration_seconds", "nx_duration_seconds"],
          List.duplicate("nx_duration_seconds", 17)
        ] do
      assert {:error, %Error{code: :invalid_panels}} = Panels.dashboard(ids)
    end

    assert {:ok, dashboard} = Panels.dashboard()
    assert length(dashboard["panels"]) == 4
    assert dashboard["refresh"] == ""
    assert dashboard["editable"] == false
    assert dashboard["links"] == []
    json = Jason.encode!(dashboard)
    assert byte_size(json) < 65_536
    assert Jason.decode!(json)["panels"] |> length() == 4
  end
end
