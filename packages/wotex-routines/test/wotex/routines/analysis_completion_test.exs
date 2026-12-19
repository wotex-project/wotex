defmodule Wotex.Routines.AnalysisCompletionTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Analysis, AnalysisResult, Error, Model}
  alias Wotex.Routines.Test.ContinuationFixtures, as: F
  alias Wotex.Routines.Test.TraceFixtures, as: T

  Code.require_file("../../support/continuation_fixtures.exs", __DIR__)
  Code.require_file("../../support/trace_fixtures.exs", __DIR__)

  @graphs [
    {"proposal", 3, 5, 2},
    {"receipt", 12, 37, 5},
    {"satisfaction", 14, 45, 5},
    {"condition", 8, 44, 2},
    {"delay", 20, 68, 5}
  ]

  test "all declared bounded completions agree for both literals, clocks and input representations" do
    for graph <- @graphs, value <- [false, true], grammar <- [1, 2] do
      c = example(graph, value, grammar)
      assert :ok = verify(c, c.result)
      assert {:ok, native} = AnalysisResult.new(c.result, c.limits)
      assert :ok = verify(c, native)
      assert :ok = verify(c, JSON.decode!(JSON.encode!(c.result)))
      assert :ok = verify(%{c | program: c.program.data}, native)
    end
  end

  test "a matching binding alone cannot establish completion or exact graph counts" do
    for graph <- @graphs do
      c = example(graph, true, 1)

      incomplete = %{
        c.result
        | "execution" => "timeout",
          "reason" => "budget_exhausted",
          "counts" => %{"states" => nil, "transitions" => nil}
      }

      for changed <- [
            incomplete,
            %{incomplete | "execution" => "unavailable", "reason" => "backend_unavailable"},
            %{incomplete | "execution" => "truncated"},
            update_in(c.result, ["counts", "states"], &(&1 - 1)),
            update_in(c.result, ["counts", "transitions"], &(&1 - 1))
          ] do
        assert :ok = AnalysisResult.current(changed, c.request["binding"], c.limits)
        assert {:error, %Error{code: :analysis_completion_mismatch}} = verify(c, changed)
      end
    end
  end

  test "each subject is checked independently in the current request and the saved record" do
    c = example(hd(@graphs), false, 1)
    assert :ok = verify(c, c.result)
    assert map_size(c.request["binding"]) == 11

    for key <- Map.keys(c.request["binding"]) do
      changed = put_in(c.request, ["binding", key], T.digest("replacement"))

      assert {:error, %Error{code: :stale_analysis_binding}} =
               verify(%{c | request: changed}, c.result)

      record =
        if key == "budget_digest",
          do: budget(c, %{"total_ms" => 900}).result,
          else: put_in(c.result, ["binding", key], T.digest("replacement"))

      assert {:error, %Error{code: :stale_analysis_evidence}} = verify(c, record)

      assert {:error, %Error{}} =
               verify(c, %{c.result | "binding" => Map.delete(record["binding"], key)})
    end
  end

  test "a changed source, mapping, installed behaviour, compiler or policy replaces the binding" do
    c = example(hd(@graphs), false, 1)
    assert :ok = verify(c, c.result)
    [basis] = c.context["bases"]
    binding = put_in(c.context, ["bindings", "actuator", "thing_id"], "urn:workcell:replacement")

    behaviour = %{
      c.context
      | "bases" => [%{basis | "implementation_digest" => T.digest("new implementation")}]
    }

    compiler = %{c.context | "compiler_basis" => T.digest("new compiler")}

    for {key, next, scope} <- [
          {"source_digest", F.compile(c, %{"revision" => "2"}), c.scope},
          {"model_digest", F.compile(c, %{"steps" => F.effect("apply", true)}), c.scope},
          {"mapping_digest", F.compile(%{c | context: binding}), c.scope},
          {"behaviour_digest", F.compile(%{c | context: behaviour}), c.scope},
          {"compiler_basis", F.compile(%{c | context: compiler}), c.scope},
          {"policy_digest", c, %{c.scope | "policy_digest" => T.digest("new policy")}}
        ] do
      assert {:ok, model} = Model.compile(next.program, scope, c.profile, c.limits)
      request = T.request(model, c.time, {3, 5, 65_536})
      request = budget(%{c | request: request}, %{"max_depth" => 2}).request
      refute request["binding"][key] == c.request["binding"][key]

      assert {:error, %Error{code: :stale_analysis_binding}} =
               verify(%{next | scope: scope}, c.result)

      assert {:error, %Error{code: :stale_analysis_evidence}} =
               verify(%{next | scope: scope, request: request}, c.result)
    end
  end

  test "time, runtime and budget changes require a fresh result even with the same model" do
    c = example(List.last(@graphs), true, 2)

    for {field, key, changed} <- [
          {"runtime", "runtime_digest", %{"executable_digest" => T.digest("interpreter")}},
          {"runtime", "runtime_digest", %{"ex_maude_digest" => T.digest("library")}},
          {"time_basis", "time_basis_digest", %{"clock_generation" => "clock:2"}},
          {"time_basis", "time_basis_digest", %{"utc_generation" => "utc:2"}},
          {"effective_limits", "budget_digest", %{"total_ms" => 2_000}}
        ] do
      request = update_in(c.request, [field], &Map.merge(&1, changed))

      assert {:error, %Error{code: :stale_analysis_binding}} =
               verify(%{c | request: request}, c.result)

      rebound = put_in(request, ["binding", key], T.hash(request[field]))

      assert {:error, %Error{code: :stale_analysis_evidence}} =
               verify(%{c | request: rebound}, c.result)
    end
  end

  test "rehashing the budgets cannot explain a graph beyond the depth, size or output bound" do
    for graph <- @graphs do
      c = example(graph, true, 1)
      model_size = byte_size(c.model.data["model_bytes"])
      c = budget(c, %{"max_model_bytes" => model_size})
      exact = fit_output(c, 4)
      assert :ok = verify(exact, exact.result)

      for {key, code} <- [
            {"max_depth", :analysis_completion_bound},
            {"max_model_bytes", :analysis_completion_bound},
            {"max_output_bytes", :analysis_output_bound}
          ] do
        smaller = budget(exact, %{key => exact.request["effective_limits"][key] - 1})
        assert :ok = AnalysisResult.current(smaller.result, smaller.request["binding"], c.limits)
        assert {:error, %Error{code: ^code}} = verify(smaller, smaller.result)
      end

      for {key, count} <- [{"max_states", "states"}, {"max_transitions", "transitions"}] do
        size = c.result["counts"][count] - 1
        smaller = budget(c, %{key => size})
        assert {:error, %Error{code: :analysis_bound}} = verify(smaller, smaller.result)
        lowered = put_in(smaller.result, ["counts", count], size)
        assert {:error, %Error{code: :analysis_completion_bound}} = verify(smaller, lowered)
      end
    end
  end

  test "untrusted structs, malformed records and unsupported scopes are refused" do
    c = example(hd(@graphs), true, 2)
    assert {:ok, native} = AnalysisResult.new(c.result, c.limits)

    for malformed <- [nil, self(), %{}, Map.put(c.result, "extra", 1), %{native | data: "old"}] do
      assert {:error, %Error{}} = verify(c, malformed)
    end

    for key <- ~w(program scope request profile limits)a do
      assert {:error, %Error{}} = verify(Map.put(c, key, nil), c.result)
    end

    scope = %{c.scope | "profile" => "unsupported"}
    assert {:error, %Error{code: :unsupported_model_scope}} = verify(%{c | scope: scope}, native)
    assert :ok = verify(c, native)
  end

  defp verify(c, result) do
    Analysis.verify_completion(result, c.program, c.scope, c.request, c.profile, c.limits)
  end

  defp budget(c, changes) do
    selection = Map.merge(c.request["effective_limits"], changes)
    binding = %{c.request["binding"] | "budget_digest" => T.hash(selection)}
    update = %{"effective_limits" => selection, "binding" => binding}
    %{c | result: Map.merge(c.result, update), request: Map.merge(c.request, update)}
  end

  defp fit_output(c, n) do
    {:ok, bytes} = Wotex.JSON.encode(c.result)

    if byte_size(bytes) == c.request["effective_limits"]["max_output_bytes"] do
      c
    else
      assert n > 0
      fit_output(budget(c, %{"max_output_bytes" => byte_size(bytes)}), n - 1)
    end
  end

  defp example({name, states, transitions, depth}, literal, grammar) do
    root = List.to_string(:code.priv_dir(:wotex_routines))
    path = Path.join(root, "vectors/wro-04-#{name}-prefix.json")
    %{"scope" => scope} = JSON.decode!(File.read!(path))
    steps = steps(name, literal)

    c =
      if name == "condition" do
        F.compile(F.fixture(sensor: true), %{
          "condition" => %{"op" => "gt", "binding" => "sensor", "value" => 2000},
          "steps" => steps
        })
      else
        F.compile(F.fixture(), %{"steps" => steps})
      end

    time =
      if grammar == 1,
        do: c.time,
        else: Map.merge(c.time, %{"format" => "wotex.routines.time@2", "utc_generation" => "utc:1"})

    {:ok, model} = Model.compile(c.program, scope, c.profile, c.limits)
    request = T.request(model, time, {states, transitions, 65_536})

    result = %{
      "format" => "wotex.routines.analysis.result@1",
      "validity" => "valid",
      "findings" => [],
      "execution" => "completed_bounded",
      "admission" => "inconclusive",
      "reason" => nil,
      "counts" => %{"states" => states, "transitions" => transitions}
    }

    c
    |> Map.merge(%{scope: scope, model: model, request: request, result: result, time: time})
    |> budget(%{"max_depth" => depth})
  end

  defp steps("delay", literal) do
    [delay, effect] = F.delayed_effect()["steps"]
    %{F.delayed_effect() | "steps" => [delay, %{effect | "input" => literal}]}
  end

  defp steps(_, literal), do: F.effect("apply", literal)
end
