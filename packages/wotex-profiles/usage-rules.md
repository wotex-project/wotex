# Wotex Profiles usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-profiles/specs/catalogue.yaml)
says which parts are implemented.

## Reading

- Pass all eight `Wotex.Profiles.Limits` values. There are no defaults.
- Choose the profiles, definitions and bindings yourself. The package does not
  search for them.
- Match errors by `code` and `path`.
- Store original bytes yourself if you need them. `new/2` recalculates the
  meaning-based hash and clears the hash of the original bytes.
- Treat references as names. Do not fetch them or turn them into module names.

## Bindings and compilation

- Register each binding with `Wotex.Profiles.Binding.new/2`. After changing its
  selector, operations or raw value format, calculate a new digest.
- A digest shows that a description is unchanged. Test the decoder separately.
- Give `Compiler.check/3` or `Compiler.compile/4` every definition, binding and
  contract that the profile needs. Only `compile/4` compares a real device.
- Two quantities with equal dimensions can still mean different things.

## Values

- Use `Interpreter.project/3` for one report. For several readings
  from the same capture, `Interpreter.project_many/3` checks the
  profile once and keeps input order. Check the list limits and
  handle a refusal of the whole batch.
- Expect `%{"type" => "null"}` for invalid or missing values, and keep the `quality`
  with it.
- Do not round, clip or convert a value yourself after a refusal.
- Do not use the receipt time as the source time.
- Check stored proposals again with `Wotex.Profiles.Proposal.new/2`.
- A proposal is data, not permission. Your application decides whether to trust the
  source and act.

## Authoring

- Use `Wotex.Profiles.Validation.check/3` for every profile, whether a person, an
  importer or an AI tool wrote it.
- Validate again after exporting a new contract. A report against an older contract
  does not carry over.
- A compatible profile still needs review and a test with the device.
