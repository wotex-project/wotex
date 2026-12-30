# Wotex Lab usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-lab/specs/catalogue.yaml)
says which parts are implemented.

## Purpose

- Use Lab for learning and experiments. It is not a production framework, a login system
  or a general AI agent.
- Do not treat a passing experiment as proof that a real device or another package works.

## Running

- Start each `Wotex.Lab` under your own supervisor.
- Check a scenario before starting it, and set limits for steps and time.
- For a `Wotex.Lab.Rehearsal`, supply normalized values and simulated time.
  Keep review tickets inside one replay and read feedback independently.
  A rehearsal never invokes a Thing.
- Clean up after a run that was cancelled or only partly started.
- Expect an error from a feature whose optional package is missing.

## Results

- A prediction, suggestion, proof or counterexample never gives permission to act.
- Record which versions, inputs and environment produced a result.

## Services

- Start metrics storage, AI questions, the Workbench and Nerves hosts yourself. Loading
  the package opens no port, downloads no model and calls no service.
- Keep passwords and personal data out of notebooks, records and exported data.
- Stop a formal verification pool with `Profile.stop/4`, using its pool PID and profile.
  Check for `%{reaped: count}` before using the name again.
