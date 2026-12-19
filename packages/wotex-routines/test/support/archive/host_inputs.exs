defmodule ArchiveHost.Inputs do
  @moduledoc false

  alias DecisionArchiveInputs, as: Input
  alias Wotex.Routines.{Schedule, Temporal}

  @spec owner(non_neg_integer(), map()) :: map()
  def owner(scope, steps \\ Input.effect()) do
    base = Input.base()
    due = base.time["utc_low_ms"]
    schedule = schedule(base, due)

    trigger = %{
      "kind" => "due",
      "schedule_id" => schedule.data["schedule_id"],
      "schedule_basis" => schedule.data["definition_digest"]
    }

    c = Input.compile(base, "host:sample", steps: steps, trigger: trigger)
    query = %{"from_ms" => due, "until_ms" => due + 1, "limit" => 1}
    {:ok, page} = Temporal.page(schedule, query, base.time, nil, base.limits)
    [point] = page["occurrences"]
    {:ok, event} = Temporal.event(schedule, point, c.program, base.time, base.profile, base.limits)
    input = Input.input(base, [%{c | event: event.data}])

    installation = %{
      owner: "owner:one",
      author: "author:one",
      input_grant: "read:one",
      target_grant: "write:one",
      generation: 1,
      program: c.program.data["ir_digest"],
      membership: input["membership"],
      profile: base.profile.data,
      behaviour: c.context["bindings"]["output"]["basis"],
      proof: "proof:one",
      resources: c.snapshot["resource_revisions"],
      facts: c.snapshot["facts"],
      bindings: c.snapshot["binding_bases"],
      fact_revision: 1,
      continuity: "stream:one",
      clock: Map.take(base.time, ~w(format epoch clock_generation utc_generation))
    }

    %{
      scope: scope,
      revision: 1,
      basis_revision: 1,
      original: point["original"],
      issued_time: input["time"],
      period: schedule.data["period_ms"],
      due: due,
      until: due + schedule.data["late_window_ms"],
      installed: installation,
      approved: installation,
      active: true,
      cancelled: false,
      constraint: "allowed",
      override: "none",
      capacity: 1,
      higher_risk_capacity: 1,
      root_limit: 1,
      profile: base.profile,
      limits: base.limits,
      input: input
    }
  end

  @spec schedule(map(), integer()) :: Schedule.t()
  def schedule(base, due) do
    raw = %{
      "format" => "wotex.routines.schedule@1",
      "kind" => "interval",
      "schedule_id" => "host:interval",
      "definition_digest" => "sha256:" <> String.duplicate("0", 64),
      "late_window_ms" => 100,
      "time_basis" => "sha256:" <> String.duplicate("6", 64),
      "first_due_ms" => due,
      "period_ms" => 200
    }

    {:ok, digest} = Schedule.semantic_digest(raw, base.limits)
    {:ok, schedule} = Schedule.new(%{raw | "definition_digest" => digest}, base.limits)
    schedule
  end
end
