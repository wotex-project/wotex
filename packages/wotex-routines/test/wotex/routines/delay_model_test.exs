defmodule Wotex.Routines.DelayModelTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Error, Model}
  alias Wotex.Routines.Test.ContinuationFixtures, as: F

  Code.require_file("../../support/continuation_fixtures.exs", __DIR__)

  setup_all do
    root = List.to_string(:code.priv_dir(:wotex_routines))

    vector =
      root
      |> Path.join("vectors/wro-04-delay-prefix.json")
      |> File.read!()
      |> JSON.decode!()

    schema =
      root
      |> Path.join("schemas/wro-04-model.schema.json")
      |> File.read!()
      |> JSON.decode!()
      |> ExJsonSchema.Schema.resolve()

    %{scope: vector["scope"], runner: vector["runner"], schema: schema}
  end

  @tag timeout: 120_000
  test "every sampled rule agrees with concrete delay, cancellation and expiry under both clocks",
       ctx do
    for {delay, budget} <- [{2, 4}, {100, 1000}, {3000, 18_000}], value <- [false, true] do
      c = program(delay, budget, value)
      assert {:ok, model} = Model.compile(c.program, ctx.scope, c.profile, c.limits)
      assert {:ok, data} = Model.to_map(model, c.profile, c.limits)
      assert ExJsonSchema.Validator.validate(ctx.schema, ctx.scope) == :ok
      assert ExJsonSchema.Validator.validate(ctx.schema, data) == :ok
      assert data["model_bytes"] =~ "eq requested = #{value} ."

      samples = %{
        "start" => 0,
        "early" => delay - 1,
        "due" => delay,
        "last" => budget - 1,
        "deadline" => budget,
        "late" => budget + 1
      }

      states = scale(ctx.runner, samples)

      edges =
        Enum.map(ctx.runner["edges"], fn [from, label, to] ->
          {Enum.at(states, from), label, Enum.at(states, to)}
        end)

      assert length(states) == 20
      assert length(edges) == 68
      assert Enum.sort(edges) == Enum.sort(rules(data["model_bytes"]))

      for time <- [
            c.time,
            Map.merge(c.time, %{"format" => "wotex.routines.time@2", "utc_generation" => "utc:1"})
          ] do
        initial = %{run: nil, time: time, proposals: 0}
        c = Map.merge(c, %{time: time, samples: samples, input: value})

        starts =
          Enum.map(
            ctx.runner["paths"],
            &Enum.reduce(&1, initial, fn label, prior -> step(c, prior, label) end)
          )

        assert Enum.map(starts, &view(c, &1)) == states

        for [from, label, to] <- ctx.runner["edges"] do
          previous = Enum.at(starts, from)
          current = step(c, previous, label)

          assert view(c, current) == Enum.at(states, to),
                 inspect({from, label, to, current.run["reason"]})
        end
      end
    end
  end

  test "the profile refuses coincident samples, a shorter binding deadline and unrelated shapes",
       ctx do
    for {delay, budget} <- [{1, 100}, {100, 101}, {100, 100}, {2, 15_003}] do
      refused(program(delay, budget, false), ctx.scope)
    end

    refused(F.compile(F.fixture()), ctx.scope)
    delayed = F.delayed_effect()
    extra = Map.update!(delayed, "steps", &[F.effect("extra") | &1])
    refused(F.compile(F.fixture(), %{"steps" => extra}), ctx.scope)

    c = program(100, 1000, true)
    refused(c, %{ctx.scope | "time_policy" => "frozen_before_deadline"})
    refused(c, %{ctx.scope | "omissions" => []})
    refused(c, %{ctx.scope | "claims" => ["proposal_once"]})

    assert {:ok, model} = Model.compile(c.program, ctx.scope, c.profile, c.limits)
    changed = program(101, 1000, true)

    assert {:error, %Error{code: :stale_model_binding}} =
             Model.current(model, changed.program, ctx.scope, c.profile, c.limits)

    assert {:ok, other} = Model.compile(changed.program, ctx.scope, c.profile, c.limits)
    refute model.data["model_digest"] == other.data["model_digest"]
  end

  defp refused(c, scope) do
    assert {:error, %Error{code: :unsupported_model_scope}} =
             Model.compile(c.program, scope, c.profile, c.limits)
  end

  defp program(delay, budget, value) do
    [pause, effect] = F.delayed_effect()["steps"]

    steps = %{
      F.delayed_effect()
      | "steps" => [%{pause | "duration_ms" => delay}, %{effect | "input" => value}]
    }

    F.compile(F.fixture(), %{"run_ms" => budget, "steps" => steps})
  end

  defp scale(runner, samples) do
    d = runner["delay_ms"]
    r = runner["run_ms"]

    offsets =
      Enum.zip([0, d - 1, d, r - 1, r, r + 1], ~w(start early due last deadline late)) |> Map.new()

    for [phase, at, n] <- runner["states"], do: [phase, Map.fetch!(samples, offsets[at]), n]
  end

  defp rules(bytes) do
    regex =
      ~r/^  rl \[([a-z]+)\] : state\(([a-z]+),(\d+),(\d+)\) => state\(([a-z]+),(\d+),(\d+)\) \.$/m

    assert length(String.split(bytes, " rl ")) == 69

    for [_, label, a, t, n, b, u, m] <- Regex.scan(regex, bytes) do
      {[a, String.to_integer(t), String.to_integer(n)], label,
       [b, String.to_integer(u), String.to_integer(m)]}
    end
  end

  defp step(c, prior, label) do
    event =
      case label do
        "manual" -> c.event
        "cancel" -> %{F.resume(c).event | "kind" => "cancel"}
        _ -> F.resume(c).event
      end

    sample =
      case label do
        "epoch" ->
          %{prior.time | "epoch" => "boot:2"}

        "generation" ->
          %{prior.time | "clock_generation" => "elapsed:2"}

        "back" ->
          Map.update!(prior.time, "elapsed_ms", &(&1 - 1))

        label when is_map_key(c.samples, label) ->
          %{c.time | "elapsed_ms" => c.time["elapsed_ms"] + c.samples[label]}

        _ ->
          prior.time
      end

    assert {:ok, tx} = F.advance(%{c | time: sample, event: event}, prior.run)
    run = tx["run"]
    assert run["original"] == c.event["original"]
    assert run["spent"] == []
    assert run["deadline_ms"] == c.time["elapsed_ms"] + c.source["run_ms"]
    [_, _, effect] = run["steps"]

    for proposal <- tx["proposals"] do
      assert proposal["input"] === c.input
      assert proposal["path"] == [1]
      assert effect["started_ms"] == sample["elapsed_ms"]
      assert effect["deadline_ms"] == run["deadline_ms"]
    end

    if prior.run && List.last(prior.run["steps"])["started_ms"] do
      prior_effect = List.last(prior.run["steps"])
      assert effect["started_ms"] == prior_effect["started_ms"]
      assert effect["deadline_ms"] == prior_effect["deadline_ms"]
    end

    %{run: run, time: sample, proposals: prior.proposals + length(tx["proposals"])}
  end

  defp view(_, %{run: nil}), do: ["fresh", 0, 0]

  defp view(c, %{run: run, proposals: count}) do
    [_, delay, effect] = run["steps"]

    phase =
      case {run["status"], run["reason"]} do
        {"running", nil} ->
          assert {delay["status"], effect["status"]} in [
                   {"waiting", "unsent"},
                   {"completed", "proposed"}
                 ]

          if effect["status"] == "unsent", do: "waiting", else: "proposed"

        {"cancelled", "cancelled"} ->
          "cancelled"

        {"expired", "deadline_elapsed"} ->
          "expired"

        {"expired", "clock_regressed"} ->
          "regressed"

        {"expired", "clock_changed"} ->
          "changed"
      end

    [phase, run["last_ms"] - c.time["elapsed_ms"], count]
  end
end
