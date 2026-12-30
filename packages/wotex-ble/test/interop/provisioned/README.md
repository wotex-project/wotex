# Installed BlueZ comparison

This optional software check runs two deployments of the same production
host on Linux AArch64. One comes directly from a verified B01 build. One
comes from an offline native cache. Neither deployment needs a radio.
[WBL.07](../../../../../docs/packages/wotex-ble/specs/WBL.07-native-backend.md#wbl-b06-installed-bluez-comparison)
defines the target, assembly, staging commands, negative controls and cases.

Use disposable absolute workspaces throughout. Keep their contents outside
the checkout. Run one fresh consumer and private service per arm. Retain the
input revision, tool versions, times, archive and approval digests, results
and exit statuses independently. Discard all failed workspaces.

## Reproduce the pinned Linux inputs

Use the AArch64 base image in [linux.json](assembly/linux.json). Resolving
against today’s package index can change the system libraries. Even a
smaller set of build packages can change the dynamic loader cache. Prepare
a disposable copy of that image with the [Ubuntu snapshot](https://snapshot.ubuntu.com/)
below. Keep the system clock and package signature checks enabled.

Run these preparation commands only in the build container.

```sh
set -eu
export DEBIAN_FRONTEND=noninteractive
sed -i \
  -e 's|^URIs: .*|URIs: https://snapshot.ubuntu.com/ubuntu/20261218T000000Z/|' \
  -e 's|^Components: .*|Components: main universe|' \
  -e 's/noble-updates noble-backports/noble-updates/' \
  /etc/apt/sources.list.d/ubuntu.sources
apt-get update -o APT::Update::Error-Mode=any -qq
apt-get install -y --no-install-recommends \
  build-essential ca-certificates git pkg-config xz-utils libexpat1-dev \
  libssl-dev python3 unzip zip curl cmake ninja-build binutils file libcap2-bin
apt-get clean
```

Provision Hex and Rebar, prepare the locked dependencies and run B01
as described in the [native test guide](../../../../../docs/packages/wotex-ble/test-lanes.md).
Keep the GDBus peer toolchain in its own image. Disconnect the build
environment before the comparison. From the repository root in that
environment, check the exact tools, system libraries, links, loader cache
and package records before creating an assembly.

```sh
mix run --no-start -e '
  Code.require_file("packages/wotex-ble/test/interop/provisioned/assembly/host.exs")
  IO.puts(Wotex.BLE.Check.Provisioned.Host.inputs!()["schema"])
'
```

Expect `wotex.ble-linux-inputs@1`. Stop on any mismatch. The snapshot
reproduces a historical experiment. It grants no trust decision and
does not select versions for deployment.

## Prepare the candidates

Use the same clean revision for the host, assembly, test programs and three
Hex archives. Build the archives in each package with the sibling switch
unset, `MIX_ENV=prod` and `mix hex.build --output`. Use the deployment
names below. Take only the locked `decimal`, `ex_json_schema`, `jason` and
`telemetry` entries from the package lock for the consumer's `mix.lock`.
Preserve their Hex checksums and provide a populated offline Hex cache,
Mix archives and the pinned Rebar executable. Verify and retain the four
SHA-256 digests before installation.

| File in `/candidates` | Input to the installer |
|---|---|
| `wotex.tar` | `CORE` |
| `wotex_runtime.tar` | `RUNTIME` |
| `wotex_ble.tar` | `BLE` |
| `mix.lock` | `LOCK` |

Mount the candidates and this directory read-only at `/candidates` and
`/in`. Start in a new empty volume at `/consumer` with no network or
checkout, no `WOTEX_PATH_DEPS`, a private home and temporary writable
copies of the caches. Use the Elixir and OTP versions in
[assembly/linux.json](assembly/linux.json) with Mix at `/usr/local/bin/mix`.

```sh
HEX_OFFLINE=1 HEX_NO_UPDATE_CHECK=1 MIX_ENV=prod \
  elixir /in/installed/install.exs --pins "$CORE" "$RUNTIME" "$BLE" "$LOCK"
```

Check the elapsed installation time and lock. The installer admits regular
files from the pinned archives, checks names, duplicates and sizes and
builds the production consumer with the public dependency lock unchanged.
Use a read-only mount of the finished installation for every launch.
Do not expose the package checkout, compiler cache or build workspace to
the running consumer.

## Pin the decision

Supply a separate read-only `/decision/approval.json` of at most 1 MiB.
Use exactly the fields below and give the runner its independently
retained SHA-256 digest. Use lowercase hexadecimal digests of the exact
bytes. Reject duplicate keys. Obtain approval from the consumer's trust
process before running either arm.

| Field | Required value |
|---|---|
| `schema` | `wotex.bluez-check-approval@1` |
| `scope` | `isolated-bluez-check` |
| `assembly_sha256` | Digest of the approved `assembly.json` |
| `archive_sha256` | Object with digests keyed by `wotex`, `wotex_runtime` and `wotex_ble` |
| `lock_sha256` | Digest of the installed lock |
| `workload_sha256` | Digest of [workload.json](installed/workload.json) |
| `descriptor_sha256` | WRT.04 descriptor digest described below |
| `valid_until_ms` | Exclusive UTC expiry in Unix milliseconds |
| `disposition` | `isolated-software-check-only` |
| `release` | `blocked` |
| `exceptions` | Empty array |
| `advisories` | Array of query and response records |

In [descriptor-template.json](installed/descriptor-template.json) replace
`artifact` with the approved assembly's `package`, `profile`, `target`,
`build_identity` and `payload_identity` as one object. Compute the digest
over the canonical descriptor using the WRT.04 rules. The runner constructs
the descriptor again from the observed deployment.

For each query keep the `database` URL
`https://api.osv.dev/v1/querybatch`, `observed_ms` in UTC Unix milliseconds,
the original `query` and its matching `result`, including unresolved matches.
Use the pinned revisions of `nlohmann/json` and `dbus`, and the
`Ubuntu:24.04:LTS` source versions of `glibc`, `expat` and `gcc-14` from
`components.json`. Query before the isolated run. A match needs review for
applicability. This decision cannot approve distribution or waive a finding.

## Start the private service

Build [peer.cpp](peer.cpp) as a separate C++17 program. Provide the package's
pinned JSON header in `VENDOR` and the GIO headers and libraries through
`pkg-config`. Record the peer and GIO versions. Repeat the check with the
peer under the address and undefined behavior sanitizers.

```sh
c++ -std=c++17 -O2 -Wall -Wextra -Werror -pedantic /in/peer.cpp \
  -I"$VENDOR" -o /fixture/peer $(pkg-config --cflags --libs gio-2.0)
```

Create a new mode 0700 socket directory owned by UID and GID 65534 at
`/run/b06`. Give the peer and two daemons writable access to this directory.
Start them in separate private process namespaces. Use no external network,
no devices, no system bus and no Linux capabilities. Mount the staged
deployment read-only at `/opt/ble` for the daemons. For each of `allowed`
and `denied` set `BUS` and run the following command as UID and GID 65534.

```sh
/opt/ble/output/bin/dbus-daemon --nofork --nopidfile \
  --config-file="/in/$BUS.conf" --print-address=1
```

Wait for both sockets, then run `/fixture/peer` with the same UID and GID.
Wait for `/run/b06/control`. Only the peer owns the two service names.
Its observations use this separate Unix socket. The denied bus refuses
discovery before the request can reach the service.

## Run the comparison

Use the exact base and system closure in [assembly/linux.json](assembly/linux.json).
Start at `/consumer` as UID and GID 65534 in a private process namespace.
Require a read-only root, no capabilities, no new privileges, seccomp
filtering, loopback only, a 1 GiB memory and swap total, a 192-process limit
and a private 32 MiB non-executable `/tmp`. Mount `/opt/ble`, `/consumer`,
`/in`, `/decision` and `/run/b06` separately and read-only with no nested
mounts. Set `HOME=/tmp`, `ERL_FLAGS='+S 4:4'` and `ERL_CRASH_DUMP=/dev/null`.

Run the first command in separate fresh containers with a wrong pin, an
expired decision and a decision for a different archive set. Use the
correct pin of the respective document for the latter two. Verify that
the service stays idle. Run the second command with the valid decision
against that same service.

```sh
elixir -pa '/consumer/_build/prod/lib/*/ebin' /in/installed/check.exs \
  --expect-refusal "$REJECTED_PIN"
elixir -pa '/consumer/_build/prod/lib/*/ebin' /in/installed/check.exs "$APPROVED_PIN"
```

Require seven passing cases in `BLE_COMPARISON`, zero remaining processes,
senders and subscriptions for each, and a clean peer exit. On failure,
stop the owned processes before discarding the socket directory and
volumes. Stop both daemons after every run. Compare the two arm results
by case, method counts, launches, provenance and cleanup. File identities
must stay unchanged within one installation. Inode numbers can differ
between installations. Record timings and resident memory separately
from functional acceptance.

## Exercise verified updates

Run [B07](../../../../../docs/packages/wotex-ble/specs/WBL.07-native-backend.md#wbl-b07-installed-update-decisions)
separately after the local-pin comparison. Reuse its candidate installation,
deployment, decision and isolation settings. Use a fresh private bus pair
and peer for each consumer process. Run the operator commands in separate
offline containers with no bus or peer access. Only the operator can write
the new root-owned volume at `/authority`. Mount it read-only for each
consumer and do not overlay files. Keep the approved pin and root digest
outside that volume.

First run the following command as the operator with the empty volume,
starting in `/consumer`. The two independent ephemeral signing keys
exist only in this process. Retain the printed public root digest as
`ROOT_PIN`. The candidate metadata and the two public keys stay in the
volume. Check that the process exits successfully before continuing.

```sh
elixir -pa '/consumer/_build/prod/lib/*/ebin' /in/updates/control.exs \
  issue "$APPROVED_PIN"
```

With a fresh service, start the unprivileged consumer with the original
decision digest and the separate root pin.

```sh
elixir -pa '/consumer/_build/prod/lib/*/ebin' /in/updates/check.exs \
  advance "$APPROVED_PIN" "$ROOT_PIN"
```

Wait for `READY_FOR_VERIFIED_UPDATE`. This indicates that generation one
has read the fixture. The consumer waits up to 45 seconds. While it waits,
run the following as the operator with the same authority volume.

```sh
elixir -pa '/consumer/_build/prod/lib/*/ebin' /in/updates/control.exs \
  advance "$APPROVED_PIN" "$ROOT_PIN"
```

Require both commands and the peer to exit successfully. Keep the authority
volume, replace the service and run the next command in a fresh unprivileged
consumer with the same read-only installation.

```sh
elixir -pa '/consumer/_build/prod/lib/*/ebin' /in/updates/check.exs \
  restart "$APPROVED_PIN" "$ROOT_PIN"
```

Compare both `BLE_UPDATE` results. Require two guardian starts and reads
for the switch, one each for the restart, no mutations, confirmed local
cleanup and the same version-two receipt across processes. Check both
peer exits and the installation and lock identities. Stop both pairs of
owned daemons and discard the test volumes. The two signers, version
store and clock used here are local test inputs. Neither the decision
nor its exact version authorizes production use.
