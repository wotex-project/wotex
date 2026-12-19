# WRT-C05: Release evidence contract

Packet `WRT-C05` defines the evidence required before `wotex_runtime 0.1.0` can
be considered a public release candidate. Publication remains a manual
maintainer action.

## Package archive

The build mode uses the exact core archive.

```bash
WOTEX_CORE_ARCHIVE=/absolute/path/wotex-0.1.0.tar \
  elixir bin/check_package.exs
```

Under the sibling switch `WOTEX_PATH_DEPS=1` and with `WOTEX_CORE_ARCHIVE`
unset, the checker builds the core archive from the declared `wotex` path
dependency; this is how the package gate runs it.

To replay an existing pair, supply both absolute paths and lowercase
SHA-256 digests. Leave `WOTEX_CORE_ARCHIVE` unset for this mode.

```bash
elixir bin/check_package.exs \
  --archive "$RUNTIME_TAR" --sha256 "$RUNTIME_SHA256" \
  --core-archive "$CORE_TAR" --core-sha256 "$CORE_SHA256"
```

The check reads each file once and verifies both digests before extraction
or dependency resolution. Partial, mixed or incorrect selections fail.
This mode never invokes a package build. Both modes verify the Hex envelope,
internal checksum and regular-file inventory before writing any member.
Runtime must match this checkout byte for byte. The Core archive has its
own identity, required W3C schema and notice files, and package source
inventory. The checker resolves no alternative Core checkout. Consumers
obtain pins from a trusted source outside the checker.

The checker unpacks the archives, verifies the required
project, readme, changelog, license and notice files, runs the consumer-neutral
source scan over the unpacked source, and rejects `docs/` (specifications are
published through HexDocs, not the archive), local trackers, repository
controls, tests, build products, generated documentation, and static-analysis
state. These checks cover required and forbidden classes of content without
treating the complete archive member list as a stable API.

The checker then creates a separate Mix consumer from the unpacked Runtime and
core archives. It resolves and locks external dependencies, compiles with
warnings as errors, and exercises a supported ExposedThing dispatch and its
typed missing-handler result. The consumer also exercises the codec wire
grammar, pinned and signed update admission, two decoder instances,
stateful replacement and observation handoff, loss and cleanup on a
shared service. For concurrent updates, check one winner per version,
a monotonic record across versions and recovery of an interrupted write
under [A06](../specs/WRT.04-implementation-admission.md#a06--acceptance-obligations).
It runs all twenty-two cases without starting Core or Runtime, checks that neither
declares an application callback and resolves the full BEAM inventories
from the isolated build. Missing, skipped or excluded cases fail the check.

The lane prints SHA-256 digests for both archives and the generated consumer
lock. A successful run proves the inspected artifacts. It does not prove a Hex
registry install or authorize publication.

The [concurrent update results](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-runtime/provenance/concurrent-updates-2026-12.md)
cover both archive pairs under the two macOS toolchains and Linux arm64.

## Explicit verification lanes

Run these checks separately from `mix check` and record each result against the
exact source commit and toolchain:

```bash
WOTEX_PATH_DEPS=1 mix docs --warnings-as-errors
WOTEX_PATH_DEPS=1 mix credo --strict
WOTEX_PATH_DEPS=1 mix doctor
WOTEX_PATH_DEPS=1 mix coveralls
WOTEX_PATH_DEPS=1 mix dialyzer
WOTEX_PATH_DEPS=1 mix deps.unlock --check-unused
WOTEX_PATH_DEPS=1 mix deps.audit
WOTEX_PATH_DEPS=1 mix hex.audit
WOTEX_PATH_DEPS=1 elixir bin/check_boundary.exs
```

The supported compatibility floor is Elixir 1.18 on OTP 27. The repository
gate must pass on one available Elixir 1.18/OTP 27 pair and the current project
toolchain before recording the candidate. A successful pair proves only that
pair; it does not prove every version admitted by the Mix requirement.

Mutable command output and artifact digests belong in the ignored local tracker
defined by the completion contract. They are not normative package content.
