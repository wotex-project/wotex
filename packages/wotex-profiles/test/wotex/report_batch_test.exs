defmodule Wotex.Profiles.ReportBatchTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Profiles.{Binding, Compiler, Error, Interpreter, Projection, Proposal}
  alias Wotex.Profiles.Test.Fixtures, as: F

  defp projection(limits, channels \\ nil) do
    profile = F.json("compiler-profile")
    profile = if channels, do: Map.put(profile, "channels", channels), else: profile
    {:ok, result} = Compiler.compile(profile, F.closure(), F.json("capture"), limits)
    result
  end

  defp multi(limits) do
    [sample] = F.json("compiler-profile")["channels"]

    auxiliary =
      Map.merge(sample, %{
        "id" => "auxiliary",
        "selector" => %{"register" => 5},
        "conversion" => %{
          "kind" => "affine",
          "scale_n" => "2",
          "scale_d" => "1",
          "offset_n" => "0",
          "offset_d" => "1"
        }
      })

    excluded =
      Map.merge(sample, %{
        "id" => "excluded",
        "required" => false,
        "selector" => %{"register" => -1}
      })

    projection(limits, [auxiliary, excluded, sample])
  end

  defp singles(projection, reports, limits) do
    Enum.map(reports, fn report ->
      assert {:ok, proposal} = Interpreter.project(projection, report, limits)
      proposal
    end)
  end

  test "preserves report order, repeated channels, quality, provenance and exact conversions" do
    limits = F.limits()
    projection = multi(limits)
    sample = F.report(projection)
    aux = F.report(projection, "auxiliary")
    sentinel = put_in(sample, ["value", "value"], "-1")

    missing = %{
      aux
      | "quality" => "unknown",
        "quality_reason" => "missing",
        "value" => %{"type" => "null"}
    }

    replay = %{sample | "continuity" => "replayed", "sequence" => "9", "source_ref" => "second"}
    reports = [sample, aux, sentinel, missing, replay]
    expected = singles(projection, reports, limits)

    assert {:ok, ^expected} = Interpreter.project_many(projection, reports, limits)

    assert Enum.map(expected, & &1["normalized_value"]) == [
             sample["value"],
             %{"type" => "sint", "value" => "50"},
             %{"type" => "null"},
             %{"type" => "null"},
             sample["value"]
           ]

    for single <- reports do
      assert {:ok, [proposal]} = Interpreter.project_many(projection, [single], limits)
      assert {:ok, ^proposal} = Interpreter.project(projection, single, limits)
    end
  end

  test "rejects the first invalid report without a prefix or any supplied names" do
    limits = F.limits()
    projection = multi(limits)
    sample = F.report(projection)

    for {report, code, path} <- [
          {%{sample | "capture_epoch" => String.duplicate("d", 32)}, :stale_basis, "/reports/1"},
          {put_in(sample, ["binding", "sha256"], String.duplicate("d", 64)), :stale_basis,
           "/reports/1"},
          {%{sample | "profile_sha256" => String.duplicate("a", 64)}, :stale_basis, "/reports/1"},
          {F.report(projection, "excluded"), :unsupported_semantics, "/reports/1/channel_id"},
          {F.report(projection, "foreign-reader"), :unsupported_semantics, "/reports/1/channel_id"},
          {Map.put(sample, "foreign-reader", "value"), :invalid_input, "/reports/1"},
          {put_in(sample, ["value", "value"], "32768"), :out_of_domain, "/reports/1/value"},
          {put_in(sample, ["value", "value"], "not-a-number"), :invalid_input, "/reports/1/value"},
          {%{sample | "source_ref" => ""}, :invalid_input, "/reports/1/source_ref"}
        ] do
      assert {:error, %Error{code: ^code, path: ^path}} =
               Interpreter.project_many(projection, [sample, report, %{}], limits)
    end
  end

  test "does not reuse a previously valid projection or its limits" do
    limits = F.limits()
    projection = projection(limits)
    reports = [F.report(projection)]
    assert {:ok, [_]} = Interpreter.project_many(projection, reports, limits)

    changed =
      put_in(
        projection,
        [Access.key!(:data), "channel_plans", Access.at(0), "selector", "register"],
        7
      )

    for {candidate, current} <- [
          {changed, limits},
          {put_in(projection.inputs["limits"]["max_channels"], 1024.0), limits},
          {Map.put(projection, :extra, true), limits},
          {projection, %{limits | "max_nodes" => 4096}},
          {projection, %{}}
        ] do
      assert {:error, %Error{} = error} = Interpreter.project(candidate, hd(reports), current)
      assert {:error, ^error} = Interpreter.project_many(candidate, reports, current)
    end
  end

  test "uses the selected registration regardless of order and rechecks every binding" do
    limits = F.limits()
    [binding] = F.closure()["bindings"]

    unrelated =
      binding
      |> Map.delete("sha256")
      |> Map.put("id", "urn:example:auxiliary")
      |> Map.put("raw_value_schema", %{"type" => "integer", "maximum" => 0})

    {:ok, digest} = Binding.digest(unrelated, limits)
    other = Map.put(unrelated, "sha256", digest)
    closure = Map.put(F.closure(), "bindings", [other, binding])

    {:ok, projection} =
      Compiler.compile(F.json("compiler-profile"), closure, F.json("capture"), limits)

    report = F.report(projection)
    {:ok, expected} = Interpreter.project(projection, report, limits)

    for entries <- [[other, binding], [binding, other]] do
      reordered = put_in(projection.inputs["closure"]["bindings"], entries)
      assert {:ok, ^expected} = Interpreter.project(reordered, report, limits)
      assert {:ok, [^expected]} = Interpreter.project_many(reordered, [report], limits)
    end

    for index <- [0, 1] do
      altered =
        List.update_at([binding, other], index, &put_in(&1["raw_value_schema"]["maximum"], 5))

      invalid = put_in(projection.inputs["closure"]["bindings"], altered)

      assert {:error, %Error{code: :reference_conflict, path: "/binding/sha256"} = error} =
               Interpreter.project(invalid, report, limits)

      assert {:error, ^error} = Interpreter.project_many(invalid, [report], limits)
    end
  end

  test "requires a map for the selected registration in a retained projection" do
    limits = F.limits()
    projection = projection(limits)
    report = F.report(projection)
    [raw] = projection.inputs["closure"]["bindings"]
    {:ok, wrapper} = Binding.new(raw, limits)
    forged = put_in(projection.inputs["closure"]["bindings"], [wrapper])

    assert {:error, %Error{code: :invalid_input, path: "/binding"} = error} =
             Interpreter.project(forged, report, limits)

    assert {:error, ^error} = Interpreter.project_many(forged, [report], limits)
  end

  test "checks the list shape and count before interpreting or retaining entries" do
    limits = %{F.limits() | "max_channels" => 2}
    projection = projection(limits)
    report = F.report(projection)
    assert {:ok, [_, _]} = Interpreter.project_many(projection, [report, report], limits)

    for invalid <- [nil, [], %{}, {report}, [report | :tail], [report, report | "tail"]] do
      assert {:error, %Error{code: :invalid_input, path: "/reports"}} =
               Interpreter.project_many(projection, invalid, limits)
    end

    for extra <- [[report, report, report], [nil, nil, nil | :tail], List.duplicate(nil, 2000)] do
      assert {:error, %Error{code: :input_limit, path: "/reports"}} =
               Interpreter.project_many(nil, extra, limits)
    end

    assert {:error, %Error{code: :invalid_input, path: "/reports"}} =
             Interpreter.project_many(projection, [report, self()], limits)
  end

  test "enforces aggregate byte limits, including commas and brackets, on both lists" do
    limits = F.limits()
    initial = projection(limits)
    reports = List.duplicate(F.report(initial), 12)
    proposals = singles(initial, reports, limits)
    {:ok, input} = Wotex.JSON.encode(reports)
    {:ok, output} = Wotex.JSON.encode(proposals)
    assert byte_size(input) < byte_size(output)

    for {size, where} <- [
          {byte_size(input) - 1, "/reports"},
          {byte_size(input), "/proposals"},
          {byte_size(output) - 1, "/proposals"}
        ] do
      tight = %{limits | "max_bytes" => size}
      current = projection(tight)
      assert {:ok, _} = Interpreter.project(current, hd(reports), tight)

      assert {:error, %Error{code: :input_limit, path: ^where}} =
               Interpreter.project_many(current, reports, tight)
    end

    exact = %{limits | "max_bytes" => byte_size(output)}
    assert {:ok, ^proposals} = Interpreter.project_many(projection(exact), reports, exact)
  end

  test "applies list-wide structural and numeric bounds" do
    limits = %{F.limits() | "max_nodes" => 512}
    projection = projection(limits)
    sample = F.report(projection)

    assert {:error, %Error{code: :input_limit, path: "/reports"}} =
             Interpreter.project_many(projection, List.duplicate(sample, 40), limits)

    nested = Enum.reduce(1..16, sample, fn _, v -> [v] end)

    assert {:error, %Error{code: :input_limit, path: "/reports"}} =
             Interpreter.project_many(projection, nested, limits)

    small = %{limits | "max_numeric_digits" => 8}

    assert {:error, %Error{code: :numeric_limit, path: "/reports"}} =
             Interpreter.project_many(
               projection(small),
               [%{sample | "value" => 100_000_000}],
               small
             )
  end

  test "regenerates one shared projection while validating every returned proposal" do
    limits = F.limits()
    projection = multi(limits)
    reports = List.duplicate(F.report(projection), 24)

    calls = [
      {Compiler, :compile, 4},
      {Projection, :to_map, 2},
      {Binding, :new, 2},
      {Proposal, :new, 2}
    ]

    for {module, _, _} <- calls, do: Code.ensure_loaded!(module)
    session = :trace.session_create(__MODULE__, self(), [])

    try do
      for mfa <- calls, do: assert(1 == :trace.function(session, mfa, true, [:call_count]))
      assert {:ok, output} = Interpreter.project_many(projection, reports, limits)
      assert length(output) == 24

      # The closure and the capture each check the single binding.
      assert Enum.map(calls, &:trace.info(session, &1, :call_count)) ==
               [call_count: 1, call_count: 1, call_count: 2, call_count: 24]
    after
      :trace.session_destroy(session)
    end
  end
end
