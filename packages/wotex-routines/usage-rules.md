# Wotex Routines usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-routines/specs/catalogue.yaml)
says which parts are implemented.

## Inputs

- Build values with the documented constructors, and read them back with
  `to_map/2`. A struct built by hand has not been checked.
- Pass `limits`, `profile` and the installed context every time. There are no
  defaults.
- Match errors by `code` and `path`.
- Keep unknown separate from `false` and zero.
- Use exact integers. A conversion that would need rounding is refused.
- Never replace a missing source time with the receipt time or the current time.

## Evaluation

- Save `run` and `edge` from each result before acting on its proposals, and pass
  them back next time.
- Include every active program in the snapshot, even those that did not change.
- A proposal does not grant permission. Check policy, current state and earlier
  sends before carrying it out.
- A protocol reply does not prove that a device changed. Record each outcome as an
  event, and let the step's `completion` rule decide when it is finished.
- After an uncertain send, follow the capability's `repeat` rule. Do not simply
  retry.
- When routines share a device, use `Wotex.Routines.Collection` and
  `Wotex.Routines.Arbitration`. Do not evaluate them separately.

## Schedules

- Query a limited time span, and choose what happens when clocks change.
- Keep each occurrence's original coordinates. After the clock is replaced, ask for
  the page again.
- Do not substitute your own calendar calculation when `Wotex.Routines.Civil` or
  `Wotex.Routines.Calendar` reports that its dependency is unavailable.

## Data from Wotex Profiles

- Install a complete `Wotex.Routines.InputMapping` before calling
  `Wotex.Routines.Input.project/4`.
- Use `Input.binding_basis/3` for the matching snapshot and edge bindings.
- Keep the returned identities with the resulting report.

## Analysis

- Choose the model that matches the routine's shape in `Wotex.Routines.Model`. Do
  not simplify a routine to make it fit.
- Set the deadline before queueing the work.
- To confirm a path that a search found, replay it with the matching trace module.
  Supply every event, snapshot and time in order.
- Before reusing a saved result, call `Analysis.verify_completion/6` with the
  current program. Separately confirm who produced the result.
- A search without findings does not authorize a device operation.
