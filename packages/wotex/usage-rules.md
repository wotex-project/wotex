# Wotex usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex/specs/catalogue.yaml)
says which parts are implemented.

## Reading

- Read documents with `Wotex.ThingDescription.parse/2` or `from_map/2`, and Thing Models
  with the same functions in `Wotex.ThingModel`. Set limits for documents from others.
- Use the functions of a value, not its struct fields.
- Give Runtime and bindings only validated documents. `validate: false` skips the check of
  the Thing Description, but not the limits.
- Never download a JSON-LD context.

## Writing

- Keep members that you do not know. Your own members do not change the meaning of W3C
  terms.
- Canonical text is for comparing within this package. It is not RFC 8785 and not a
  signature format.
- Only a value that was parsed and not changed can return its original text.

## Errors

- Match `Wotex.Error` by `code`, `phase` and `path`, not by its message.
- Do not write `details` to a log without checking. It can contain parts of the input.

## Outside this package

- Protocols, passwords, permissions, storage and the current state of a device belong
  elsewhere.
