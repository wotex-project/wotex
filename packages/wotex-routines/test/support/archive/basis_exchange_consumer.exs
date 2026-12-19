defmodule BasisExchangeArchiveConsumerTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Basis, Continuum, Error, Fact, Limits, Registry, Unit}

  @extension "https://wotex.io/contracts/routines/fact/v1"
  @fields ~w(unit source_time_trust source_time_basis source_uncertainty_ms source_class source_id
             source_epoch received_at receipt_epoch receipt_ms profile_digest replay continuity
             expires_ms derivation_digest contributors)

  setup_all do
    path = Path.join(to_string(:code.priv_dir(:wotex_routines)), "vectors/wro-01.json")
    data = JSON.decode!(File.read!(path))
    {:ok, limits} = Limits.new(data["limits"])
    {:ok, registry} = Registry.new(data["registry"], limits)

    scope = %{
      "execution_id" => "exchange:execution",
      "node_id" => "exchange:node",
      "observed_at" => "2026-10-13T08:00:00Z",
      "mode" => %{
        "deployment" => "air_gapped",
        "connectivity" => "disconnected",
        "extensions" => %{}
      },
      "extensions" => %{}
    }

    %{data: data, limits: limits, registry: registry, scope: scope}
  end

  test "five installed interactions bind closed value, operation and completion contracts", c do
    expected = [
      {"property", "readproperty", "integer", "correlated_report", []},
      {"event", "subscribeevent", "boolean", "correlated_report", []},
      {"property", "writeproperty", "boolean", "reported_match", ["target"]},
      {"action", "invokeaction", "integer", "reported_match", ["target"]},
      {"action", "invokeaction", "enum", "correlated_report", ["target"]}
    ]

    actual =
      for record <- c.data["bases"] do
        assert {:ok, installed} = Basis.new(record, c.registry, c.limits)
        assert {:ok, ^record} = Basis.to_map(installed, c.registry, c.limits)
        assert record["effects"]["repeat"] == "never"

        for field <-
              ~w(security_contract lifecycle_contract required_contracts evidence timing effects) do
          assert {:error, %Error{}} = Basis.new(Map.delete(record, field), c.registry, c.limits)
        end

        {record["affordance"]["type"], record["affordance"]["operation"], record["value"]["type"],
         record["evidence"]["completion"], record["effects"]["resource_roles"]}
      end

    assert actual === expected
  end

  test "the complete import graph rejects a missing, substituted or cyclic dependency", c do
    [security, lifecycle | rest] = c.data["registry"]
    missing = [lifecycle | rest]
    changed = [%{security | "version" => "other"} | missing]

    for registry <- [missing, changed] do
      assert {:error, %Error{code: :unknown_required_contract}} = Registry.new(registry, c.limits)
    end

    cycle = [
      %{security | "requires" => [Map.delete(lifecycle, "requires")]},
      %{lifecycle | "requires" => [Map.delete(security, "requires")]} | rest
    ]

    assert {:error, %Error{code: :cyclic_contract}} = Registry.new(cycle, c.limits)
  end

  test "exchange keeps every quality, replay flag, receipt clock and source epoch", c do
    cases =
      for {quality, value} <- [
            {"usable", 2500},
            {"invalid", -32_768},
            {"stale", 2499},
            {"unknown", nil}
          ],
          replay <- ~w(fresh retained replayed),
          continuity <- ~w(continuous baseline lost),
          {epoch, sequence} <- [{"stream:a", 65_535}, {"stream:b", 0}] do
        data = %{
          c.data["fact"]
          | "quality" => quality,
            "value" => value,
            "replay" => replay,
            "continuity" => continuity,
            "source_epoch" => epoch,
            "sequence" => sequence,
            "received_at" => nil,
            "source_time" => "1969-12-31T23:59:59.999999Z"
        }

        exchange(c, data)
      end

    assert length(cases) == 72
  end

  test "neither an incomplete exchange nor a lossy observed instant can manufacture a Fact", c do
    raw = c.data["fact"]
    wire = exchange(c, raw)
    extension = wire["extensions"][@extension]

    for key <- @fields do
      removed = put_in(wire, ["extensions", @extension], Map.delete(extension, key))
      assert {:error, %Error{}} = Continuum.from_observation(removed, c.limits)
    end

    for wrong <- [
          Map.delete(wire, "sequence"),
          Map.delete(wire, "extensions"),
          Map.put(wire, "observed_at", "2026-10-13T07:00:00.0000001Z"),
          put_in(wire, ["extensions", @extension, "future"], true),
          put_in(wire, ["extensions", @extension, "quality"], "usable"),
          put_in(wire, ["quality", "assumed"], true)
        ] do
      assert {:error, %Error{}} = Continuum.from_observation(wrong, c.limits)
    end

    absent = %{raw | "source_time" => nil, "source_time_trust" => "unknown"}

    assert {:error, %Error{code: :missing_source_time}} =
             Continuum.to_observation(absent, c.scope, [], c.limits)
  end

  test "derived data cannot outlive or replace a contributor", c do
    raw = c.data["fact"]

    first = %{
      "fact_id" => "sample:before",
      "source_id" => "origin:one",
      "source_epoch" => "stream:a",
      "sequence" => 1,
      "receipt_epoch" => raw["receipt_epoch"],
      "expires_ms" => raw["expires_ms"]
    }

    second = %{first | "fact_id" => "sample:other", "source_id" => "origin:two"}

    derived = %{
      raw
      | "source_class" => "derived_report",
        "derivation_digest" => "sha256:" <> String.duplicate("9", 64),
        "contributors" => [first, second]
    }

    wire = exchange(c, derived)

    for contributors <- [
          [],
          [first, first],
          [first, %{second | "receipt_epoch" => "retired"}],
          [first, %{second | "expires_ms" => raw["expires_ms"] - 1}]
        ] do
      wrong = put_in(wire, ["extensions", @extension, "contributors"], contributors)
      assert {:error, %Error{}} = Continuum.from_observation(wrong, c.limits)
    end
  end

  test "voltage and fraction stay distinct and affine conversion stays exact", c do
    maximum = 9_223_372_036_854_775_807
    unit = c.data["fact"]["unit"]
    {:ok, temperature} = Unit.new(unit, c.limits)
    {:ok, kelvin} = Unit.new(%{unit | "name" => "K", "scale_d" => 1, "offset_n" => 0}, c.limits)
    assert Unit.convert(2485, temperature, kelvin, c.limits) === {:ok, 298}

    assert {:error, %Error{code: :inexact_conversion}} =
             Unit.convert(2486, temperature, kelvin, c.limits)

    base = %{
      unit
      | "dimension" => "electric_potential",
        "name" => "mV",
        "min" => 0,
        "max" => maximum,
        "offset_n" => 0,
        "offset_d" => 1,
        "scale_d" => 1000
    }

    {:ok, voltage} = Unit.new(base, c.limits)
    {:ok, fraction} = Unit.new(%{base | "name" => "ratio", "dimension" => "fraction"}, c.limits)
    {:ok, scaled} = Unit.new(%{base | "scale_n" => maximum}, c.limits)

    assert {:error, %Error{code: :incompatible_dimension}} =
             Unit.convert(3200, voltage, fraction, c.limits)

    assert {:error, %Error{code: :integer_overflow}} = Unit.convert(2, scaled, voltage, c.limits)
  end

  defp exchange(c, raw) do
    assert {:ok, proposal} = Continuum.to_observation(raw, c.scope, [], c.limits)
    assert {:ok, wire} = WotexContinuum.to_map(proposal)
    assert wire["observed_at"] === raw["source_time"]
    assert wire["quality"] === %{"routine_quality" => raw["quality"]}
    assert wire["sequence"] === raw["sequence"]
    assert wire["value"] === raw["value"]
    assert wire["extensions"] === %{@extension => Map.take(raw, @fields)}
    assert {:ok, %Fact{data: ^raw}} = Continuum.from_observation(wire, c.limits)
    wire
  end
end
