# Wotex Directory usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-directory/specs/catalogue.yaml)
says which parts are implemented.

## Setup

- Give each `Wotex.Directory.Service` a repository, authorization, clock and identifier
  module. The package has no storage, server or scheduler.
- Pass the user, tenant and transaction in `Wotex.Directory.Context`.

## Repository

- Make every change one atomic step. Compare the expected version in that same step.
- On a conflict, return `{:error, :conflict}`. Do not try again silently.
- Sort by identifier and continue after the cursor's last identifier. Do not use offsets.
- Move the collection revision once for each successful change. An entry that only
  expired does not change it.
- Return the exact submitted entry from a successful insert or replacement.
- Preserve fractional seconds in `modified` and `expires`. Keep `retrieved` out of storage.
- Handle your own exceptions.

## Changes

- Use `if_version` when a change depends on what you read before.
- Patches are JSON Merge Patch, not JSON Patch. Do not store a patched description
  without letting the package check it.
- Create an event only from a successful change.

## Outside this package

- Call `Wotex.Directory.expire/3` from your own job.
- Provide HTTP, event streams, delivery and recovery yourself. Search and RDF are not
  supported.
