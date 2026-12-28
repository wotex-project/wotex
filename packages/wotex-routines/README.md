# Wotex Routines

Automation rules for connected Things: "when the room passes 26 °C, turn on the
fan".

You describe a routine as data: a trigger, a condition and some steps. The package
compiles it, then works out what should happen each time something changes. It
returns **proposals**; your application decides whether to carry them out.

Evaluation is a pure function. It reads no clock, starts no process and talks to no
device, so the same inputs always give the same answer. You can therefore test a
routine without hardware, replay a decision later and check it independently.

Wotex Routines 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through Elixir
1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).
It is not on Hex yet; use a
[pinned commit](https://github.com/wotex-project/wotex#using-wotex).

## Write a routine

Temperatures here are whole hundredths of a degree, so 2,600 means 26 °C. Routines
use exact integers to avoid rounding differences between machines.

```elixir
source = %{
  "format" => "wotex.routines.source@1",
  "profile" => "bounded-composition@1",
  "id" => "cool-the-room",
  "revision" => "1",
  "parameters" => %{},
  "bindings" => ["actuator", "sensor"],
  "trigger" => %{
    "kind" => "edge",
    "binding" => "sensor",
    "direction" => "rising",
    "hysteresis" => %{"enter" => 2600, "exit" => 2400},
    "debounce_ms" => 0,
    "cooldown_ms" => 60_000
  },
  "condition" => %{"op" => "literal", "value" => true},
  "steps" => %{
    "id" => "fan-on",
    "kind" => "effect",
    "binding" => "actuator",
    "input" => true,
    "completion" => "reported_match"
  },
  "overlap" => "reject",
  "run_ms" => 10_000
}

{:ok, program} = Wotex.Routines.Compiler.compile(source, context, profile, limits)
```

The other three arguments describe your installation:

| Argument | Contains |
| --- | --- |
| `context` | What `"sensor"` and `"actuator"` refer to, and what each can do |
| `profile` | How large a routine may be: steps, waits, running time |
| `limits` | How much input to accept |

There are no defaults for these, because a hidden limit or device mapping would
change what a routine does. The
[test vectors](https://github.com/wotex-project/wotex/tree/main/packages/wotex-routines/priv/vectors)
contain complete examples, and `Wotex.Routines.Basis` documents how to describe a capability.

## Evaluate it

Pass each new report to `Wotex.Routines.Kernel.advance/7`:

```elixir
prior = %{"original" => nil, "busy" => nil, "edge" => edge}

{:ok, result} =
  Wotex.Routines.Kernel.advance(program, event, snapshot, time, prior, profile, limits)

%{"proposals" => proposals, "edge" => edge, "run" => run} = result
```

- `event` says what happened, `snapshot` holds the latest reports and `time` is the
  time you sampled.
- `prior` is what you saved from the last evaluation. Save `edge` and `run` before
  acting on `proposals`; otherwise a restart can repeat an action.
- The first report only sets a baseline. A routine never fires because your
  application restarted while the room was already hot.
- A missing or stale report is *unknown*, not false or zero. An unknown trigger
  value never fires, and an unknown condition never passes.

## Carry out a proposal

A proposal is a suggestion with everything you need to check it. Before you send
it, confirm that it is still allowed, still current and not already sent. Then
record what happened by passing the outcome back as an event.

A device acknowledging a command is not the same as the fan running. With
`"completion" => "reported_match"`, a step finishes only when the device's own
report matches the requested value.

If several routines want the same device, evaluate them together with
`Wotex.Routines.Collection` and `Wotex.Routines.Arbitration`, which find conflicts.

## Schedules

| To run | Use |
| --- | --- |
| Once, at an interval or after a countdown | `Wotex.Routines.Temporal` |
| By weekday and local time | `Wotex.Routines.Civil` |
| On a calendar recurrence | `Wotex.Routines.Calendar` |
| When a timer should wake your application | `Wotex.Routines.Driver` |

`Civil` and `Calendar` need functions that ExBooking 0.2.3, the pinned version, does
not have. Until a newer version is supported, they return `:civil_unavailable` and
`:recurrence_unavailable`.

## Check a routine

- `Wotex.Routines.Transition` re-checks a saved result with separate code.
- `Wotex.Routines.Decision` checks a decision made across several routines.
- `Wotex.Routines.Analysis` searches a simplified model for sequences that break a
  rule, such as proposing a write while its condition is false. It needs ExMaude 0.5.0 and a Maude
  interpreter, and supports the few routine shapes listed in
  `Wotex.Routines.Model`.
- `Wotex.Routines.Witness` replays a sequence that a search found.

A clean search covers the simplified model, not your devices.

## Bring in other data

`Wotex.Routines.Continuum` converts Wotex Continuum observations into reports.
`Wotex.Routines.Input` does the same for values read through Wotex Profiles, which
is an optional dependency.

## Development

Run commands from the repository root:

```console
mix pkg wotex-routines test test/wotex/routines/basis_test.exs
mix check.fast --package wotex-routines
mix pkg wotex-routines check --no-retry
```

The [specifications](../../docs/packages/wotex-routines/specs/WRO.02-source-kernel.md)
define the exact behavior, and the
[catalogue](../../docs/packages/wotex-routines/specs/catalogue.yaml) records what is
implemented.

### Check how a condition handles missing observations

If one window is closed and another sensor has stopped reporting, "all
windows are open" is false. "Any window is open" is still unknown. The
answer depends on what that sensor would have reported.

To check the interpreter, pass the path to a local Maude executable from
the repository root. This check uses the optional ExMaude dependency.

```console
MIX_ENV=test mix pkg wotex-routines run --no-start bin/check_truth.exs /absolute/path/to/maude
```

The check runs `all` and `any` on every pair of answers and `not` on
each answer. Maude explores every reachable state of those tables, keeping
the lowest and highest Boolean answers alongside the interpreter's result.
For example, negating an unknown turns the highest possible answer (true)
into the lowest (false). If the two bounds agree, the interpreter must
give that answer. Otherwise it must give unknown. Deliberately breaking
each operator must produce a disagreement.

This covers arbitrary compositions of the tables. Each missing input can
vary independently. If the same sensor occurs twice, the interpreter
doesn't infer a relationship between the two occurrences. The tests check
how the machine handles nested programs, bounds and malformed stacks.
See the [predicate benchmark](bench/output/predicate.md) for time and
memory measurements.

## License

[Apache-2.0](LICENSE).
