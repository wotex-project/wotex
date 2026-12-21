# Installed Matter bridge check

Run this optional check after verifying the software workspace and all
three candidate archives. It uses the shipped bridge tests, disposable
test credentials and the pinned SDK peer. It does not touch a device.
The six synthetic cases in the ordinary archive gate remain independent.

## Prepare trusted inputs

Use a fresh Linux x86-64 environment with the Elixir, OTP and native
runtime libraries from the software test lane. Pin the runtime image
and the revision of this harness. Start each invocation with a clean
environment, without a path dependency switch, user settings or credentials.

The following paths are **isolated mount points**. Never reuse a host's
system paths. Use a separate PID namespace for each process group.
Require procfs visibility of the caller's `ns/time`, `ns/time_for_children`
and each live bridge's `ns/time`. Each connection must own a single
native Port. No additional capabilities are needed.

* Mount the approved `bin/archive_members.exs` and `bin/installed/live/`
  tree under `/harness` without the leading `bin/`, read-only.
* Mount only `wotex.tar`, `wotex_runtime.tar` and `wotex_matter.tar`
  from the candidate build at `/archives`, read-only during installation.
* Use a read-only `/payload` containing the following regular files with
  their original paths relative to the software workspace. Copy data
  files with mode `0444` and executables with mode `0555`. Preserve
  every byte. Use an isolated copy without links or nested mounts.

| Data | Paths |
| --- | --- |
| Build identities | `workspace-manifest.json`, `native-manifest.json` |
| Public test roots | `paa/Chip-Test-PAA-FFF1-Cert.der`, `paa/Chip-Test-PAA-NoVID-Cert.der` |
| SDK peer | `bin/chip-tool` |
| Controllers | `bin/wotex-matter-host`, `bin/wotex-matter-host-sanitized` |
| Bridge and helper | `wotex-matter-bridge-host` and `wotex-matter-sdk-bridge-bootstrap-test` under both `build-bridge/obj/examples/wotex-matter-host/bin/` and `build-bridge-sanitized/obj/examples/wotex-matter-host/bin/` |

Obtain the software build commit, package tree and workspace-manifest
SHA-256 from the approved build. Obtain each archive SHA-256 separately
from the archive producer. Supply lowercase hexadecimal digests. A
matching digest identifies bytes. Approval, the base image and its
dynamic dependencies remain the operator's responsibility.

## Install without a network

Start in a new empty volume at `/consumer`. Provide private Mix and Hex
homes containing the selected Hex, Rebar and complete locked registry
cache. Keep the network disabled for all four commands.

```sh
export MIX_ENV=prod HEX_OFFLINE=1 HEX_NO_UPDATE_CHECK=1
elixir /harness/installed/live/install.exs \
  "$COMMIT" "$PACKAGE_TREE" "$WORKSPACE_SHA256" \
  "$CORE_SHA256" "$RUNTIME_SHA256" "$MATTER_SHA256"
mix deps.get --check-locked
mix compile --warnings-as-errors
cmp mix.lock packages/wotex_matter/mix.lock
```

Discard the volume after any failure. Remount the completed installation
read-only and remove the archive and dependency caches. Use an independent
offline invocation to measure the installed consumer.

```sh
elixir /harness/installed/live/run.exs measure
```

Retain the `INSTALLED_IDENTITY` digest outside the volume. It covers the
application files and BEAM modules of all eight compiled projects, the
installation record, lock, project and five shipped test inputs.

## Execute the eight cases

Use a fresh isolated network with a private `eth0` interface and no
external peers or forwarding. Run as UID and GID 65534 without capabilities,
with no new privileges and a read-only root. Mount `/harness`, `/payload`
and `/consumer` read-only. Use fresh private temporary filesystems for
`/run` and `/tmp`. Set `HOME=/tmp` and start in `/run`. Keep a finite
outer timeout and bounded logs. Run the following commands in separate
containers with the same approved measurement.

```sh
timeout 780 elixir /harness/installed/live/run.exs normal "$INSTALLED_IDENTITY"
```

```sh
export ASAN_OPTIONS=detect_leaks=1:halt_on_error=1
export UBSAN_OPTIONS=halt_on_error=1
timeout 780 elixir /harness/installed/live/run.exs sanitized "$INSTALLED_IDENTITY"
```

Require exit zero, eight executed tests and a final `INSTALLED_BRIDGE`
record in each mode. Verify the pins against the approved inputs. Keep
that record only. SDK diagnostics can contain private fixture data.
Drop the private state and remove the isolated network after execution.

Repeat with an incorrect archive pin, workspace pin, source revision,
package tree and installed measurement. Each must fail before native
startup. An unavailable prerequisite leaves this profile unqualified.
Successful execution covers these two shared-SDK builds only.
