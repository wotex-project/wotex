Code.require_file("../../support/trace_fixtures.exs", __DIR__)
Code.require_file("../../support/satisfaction_fixtures.exs", __DIR__)

defmodule Wotex.Routines.SatisfactionModelTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Error, Model}
  alias Wotex.Routines.Test.ContinuationFixtures, as: F
  alias Wotex.Routines.Test.SatisfactionFixtures, as: S
  alias Wotex.Routines.Test.TraceFixtures, as: T

  setup_all do
    vector = S.vector()

    schema =
      :wotex_routines
      |> :code.priv_dir()
      |> List.to_string()
      |> Path.join("schemas/wro-04-model.schema.json")
      |> File.read!()
      |> JSON.decode!()
      |> ExJsonSchema.Schema.resolve()

    %{scope: vector["scope"], runner: vector["runner"], schema: schema}
  end

  test "the emitted rules expand to the full independent graph for both literals", ctx do
    graph = ctx.runner
    states = graph["states"]
    paths = T.paths(graph)
    assert length(states) == 14
    assert length(graph["edges"]) == 45
    assert Enum.sort(Map.keys(paths)) == Enum.sort(states)
    longest = Enum.max_by(Map.values(paths), &length/1)
    assert length(longest) == 5

    expected =
      Enum.map(graph["edges"], fn edge ->
        {state(edge["from"]), edge["event"], state(edge["to"])}
      end)

    assert expected == Enum.uniq(expected)

    for value <- [false, true] do
      c = S.example(value, 1)
      assert {:ok, model} = Model.compile(c.program, ctx.scope, c.profile, c.limits)
      assert {:ok, data} = Model.to_map(model, c.profile, c.limits)
      assert :ok = ExJsonSchema.Validator.validate(ctx.schema, ctx.scope)
      assert :ok = ExJsonSchema.Validator.validate(ctx.schema, data)
      bytes = data["model_bytes"]
      assert bytes =~ "mod ROUTINE-SATISFACTION-PREFIX is"
      assert bytes =~ "eq requested = #{value} ."
      assert bytes =~ "ops none ack match satisfied : -> Evidence"
      assert Enum.sort(expand(bytes, states)) == Enum.sort(expected)
    end
  end

  test "every edge agrees with the actual step, emitted input, held spend and receipts", ctx do
    paths = T.paths(ctx.runner)

    for literal <- [false, true], grammar <- [1, 2] do
      c = S.example(literal, grammar)

      reached =
        Map.new(paths, fn {state, path} ->
          {state, Enum.reduce(path, {nil, 0}, &advance(c, &1, &2))}
        end)

      for edge <- ctx.runner["edges"] do
        advance(c, edge, Map.fetch!(reached, edge["from"]))
      end
    end
  end

  test "only an exact current match can introduce satisfaction before handoff" do
    c = S.example(false, 1)
    assert {:ok, first} = F.advance(c)
    assert {:ok, held} = F.advance(%{c | event: S.event(c, "held")}, first["run"])
    assert {:ok, sent} = F.advance(%{c | event: S.event(c, "handoff")}, held["run"])
    input = %{c | event: S.event(c, "satisfied")}

    for run <- [first["run"], held["run"]] do
      for bad <- [
            put_in(input.snapshot["facts"]["actuator"], nil),
            put_in(input.snapshot["facts"]["actuator"]["value"], true),
            put_in(input.snapshot["facts"]["actuator"]["source_epoch"], "changed"),
            put_in(input.event["fact_id"], "other")
          ] do
        assert {:error, %Error{code: :invalid_satisfaction}} = F.advance(bad, run)
      end

      assert {:ok, done} = F.advance(input, run)
      assert done["run"]["spent"] == run["spent"]
      [step] = done["run"]["steps"]
      assert step["receipts"]["admission"] == hd(run["steps"])["receipts"]["admission"]
      assert {:ok, duplicate} = F.advance(input, done["run"])
      assert duplicate["run"] === done["run"]

      assert {:error, %Error{code: :conflicting_receipt}} =
               F.advance(put_in(input.event["ref"], "other"), done["run"])
    end

    assert {:error, %Error{code: :out_of_order_receipt}} = F.advance(input, sent["run"])
  end

  test "the earlier receipt grammar and unrelated assumptions cannot select this scope", ctx do
    c = S.example(true, 1)
    {:ok, model} = Model.compile(c.program, ctx.scope, c.profile, c.limits)

    for scope <- [
          %{ctx.scope | "profile" => "receipt-prefix@1"},
          %{ctx.scope | "environment" => "manual_staged_receipts_one_original"},
          %{ctx.scope | "omissions" => []},
          %{ctx.scope | "claims" => ["proposal_once"]}
        ] do
      assert {:error, %Error{code: :unsupported_model_scope}} =
               Model.compile(c.program, scope, c.profile, c.limits)
    end

    delayed = F.compile(F.fixture(), %{"steps" => F.delayed_effect()})

    assert {:error, %Error{code: :unsupported_model_scope}} =
             Model.compile(delayed.program, ctx.scope, c.profile, c.limits)

    changed = S.example(false, 1)

    assert {:error, %Error{code: :stale_model_binding}} =
             Model.current(model, changed.program, ctx.scope, c.profile, c.limits)

    bytes = String.replace(model.data["model_bytes"], "false, satisfied", "true, satisfied")
    digest = "sha256:" <> Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
    forged = %{model.data | "model_bytes" => bytes, "model_digest" => digest}

    assert {:error, %Error{code: :stale_or_forged_model}} =
             Model.to_map(forged, c.profile, c.limits)
  end

  defp advance(c, edge, {run, count}) do
    assert {:ok, result} = F.advance(%{c | event: S.event(c, edge["event"])}, run)
    inputs = Enum.map(result["proposals"], & &1["input"])
    assert inputs === if(run, do: [], else: [c.source["steps"]["input"]])
    count = count + length(inputs)
    assert view(result["run"], count) === edge["to"]
    {result["run"], count}
  end

  defp view(run, count) do
    [step] = run["steps"]
    phase = if step["status"] == "handed_off", do: "handed", else: step["status"]
    receipts = step["receipts"]
    stopped = run["status"] in ~w(partial completed refused failed unknown cancelled expired)
    [phase, count, length(run["spent"]), receipts["handoff"] != nil, evidence(receipts), stopped]
  end

  defp evidence(%{"satisfied" => %{"outcome" => "matched"}} = receipts) do
    assert Enum.all?(Map.drop(receipts, ~w(admission satisfied)), fn {_, receipt} ->
             is_nil(receipt)
           end)

    "satisfied"
  end

  defp evidence(%{"reported_match" => %{"outcome" => "accepted"}}), do: "match"
  defp evidence(%{"protocol_response" => %{"outcome" => "accepted"}}), do: "ack"
  defp evidence(_), do: "none"

  defp state(values), do: Enum.join(values, ", ")

  defp expand(bytes, states) do
    rules =
      Regex.scan(~r/rl \[([^\]]+)\] : state\(([^)]+)\) => state\(([^)]+)\) \./, bytes,
        capture: :all_but_first
      )

    assert length(rules) == 34

    Enum.flat_map(rules, fn [label, left, right] ->
      name = hd(String.split(label, "-"))

      if String.contains?(left, ":") do
        assert left === right
        [phase | _] = String.split(left, ", ")
        assert left == phase <> ", N:Nat, S:Nat, H:Bool, E:Evidence, Z:Bool"
        for [^phase | _] = source <- states, do: {state(source), name, state(source)}
      else
        [{left, name, right}]
      end
    end)
  end
end
