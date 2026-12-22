# Wotex Continuum usage rules

Rules for code that calls this package. They cover the whole specification at schema
version 2.0.0; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-continuum/specs/catalogue.yaml)
says which parts are implemented.

## Messages

- Create every value with its `from_map/1`, and read JSON with `WotexContinuum.Codec`.
  Do not build or trust a struct directly.
- Set limits when you decode data from outside.
- Keep `schema_version`, and check it against the schema that comes with the package.
- Canonical JSON from this package is not RFC 8785.

## Meaning

- A value does nothing by itself. An `ActionIntent` is a request, not permission.
- A capability is what a program says about itself. A delivery is what a sender reports.
- An unknown result stays unknown until your application has checked what happened.

## Lifecycle

- Change a state only with `WotexContinuum.Lifecycle.transition/4`. Each change adds 1 to
  the generation.
- Save each generation in one transaction. Starting, stopping and recovering programs is
  up to you.

## Outside this package

- Identity, permission, sending, storage, queues, retries, clocks and passwords belong to
  your application.
