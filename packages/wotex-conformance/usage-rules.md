# Wotex Conformance usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-conformance/specs/catalogue.yaml)
says which parts are implemented.

## Running

- Load test cases with `Wotex.Conformance.load_corpus/1`, which checks their digests.
- Build subjects, targets and environments with their own functions, not as structs.
- Start the adapter as a program with fixed arguments. Never use a shell.
- Set a time and output limit, and pass only the environment variables that it needs.
- Isolate a library that you do not trust. Stopping the adapter may not stop programs that
  it started.

## Adapters

- Answer only from the question. Never give the adapter the expected answer, and never
  let it decide by the ID of the case.
- Test the archive itself, not a copy of the library from somewhere else.

## Reports

- Keep `fail`, `unsupported`, `not_run` and `infrastructure_error` apart. Only `fail`
  means that the library gave a wrong answer.
- A wrong configuration is an error, not a report.
- Do not add raw answers or passwords to a report.
- A passing report is about one file and these cases. It is not a certificate.
