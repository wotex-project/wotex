# Independent Matter controller

This optional software check runs [Matter.js 0.18.2](https://github.com/matter-js/matter.js/releases/tag/v0.18.2)
as the commissioner and client of the installed bridge. It uses no controller
from the bridge SDK. The server and development attestation material still
come from the selected software build. All identities and changes are local
to the test. Nothing connects to a home network or a physical device.

## Prepare a controller

Use the unprivileged Linux x86-64 environment, private network, verified
application installation, approved binaries, mounts and clean process
environment in the [live check](../live/installed-bridge.md). Add this directory to
the trusted harness at `/harness/installed/independent`. Keep the exact
harness revision and the runtime image digest. Use a fresh private PID
namespace for each run. Keep the two test participants alone on the network,
with IP multicast and UDP available on `eth0`.

Prepare a separate, empty directory for a read-only mount at `/peer`.
Build it without a device or application store. Its two direct children are
`runtime` and `candidate`.

* Put the `node` executable from [Node.js 26.15.1 for Linux x64](https://nodejs.org/dist/v26.15.1/SHASUMS256.txt)
  and Debian 12 amd64 `libatomic1` 12.2.0-14+deb12u1's regular
  `libatomic.so.1` file in `runtime`. Resolve the library link when copying.
  The archive SHA-256 values are
  `382e7f8a496c242fcfa2063d23d7904cb5b0629a6cb059e26548f047511e41ae`
  and `fbd4e154a6b444229ea002cc209df099209c0adc09102e5fd21239a3d2b55e2d`.
  Verify the extracted files against the pins in `peer.exs`.
  The image provides the remaining dynamic libraries.
* Copy `controller.mjs`, `package.json` and `package-lock.json` from this
  directory into `candidate`. Run the following in that copy with npm
  11.21.3 and a private registry cache populated from the reviewed lock.
  Inspect package integrity, licenses and advisories before approving a run.
  The locked Matter.js packages use Apache-2.0 and the Noble dependencies
  use MIT. No dependency source or executable belongs in the Matter archive.

```sh
npm ci --offline --ignore-scripts --no-audit --no-fund --os=linux --cpu=x64 --libc=glibc
npm ls --all
```

Keep all output files, including npm's hidden lock. Set directories and
`node` to mode 0555 and all other files to 0444. The mount contains 27,518
regular files. No links or nested mounts are allowed. Keep it separate
from writable state. Recreate it from trusted inputs to measure it before
execution. A measurement of an unknown installation grants no trust.

## Run

First run the measurement command with no network. The output covers every
path and file digest. Retain the approved value separately from the
installation under test. Obtain `CONSUMER_PIN` from the live check.

```sh
elixir /harness/installed/independent/run.exs measure
```

Then run each of these in a fresh container on the isolated network.
Use a 780-second outer deadline and remove the entire container, including
the private `/run` and `/tmp` volumes, on every outcome.

```sh
elixir /harness/installed/independent/run.exs normal "$CONSUMER_PIN" "$PEER_PIN"
elixir /harness/installed/independent/run.exs sanitized "$CONSUMER_PIN" "$PEER_PIN"
```

The two modes select the **bridge** and matching test-material helper.
The controller stays identical. Its commissioning policy accepts the two
pinned development roots offline. The test declaration and the date of
the new local trust store produce two required informational findings.
A warning, error or different finding fails commissioning. This policy
is specific to these development certificates.

Require one passed test, exit status zero and a final `INDEPENDENT_BRIDGE`
record per run. Check the controller and application measurements,
archive identities, native workspace, module counts and zero remaining
helpers. The test requires an initial light report, an approved change,
an explicit refusal without a handler, and an independent fresh command
after local cancellation. Local cancellation proves only that the client
stops delivering reports. Keep raw logs private. No production trust,
commercial controller, physical change or certification follows.

## Two independent fabrics

Review the script and remeasure the installation. Keep `cases.json`,
`records.exs`, `fabric_trace.exs` and `fabrics_test.exs` in the trusted
harness. The peer tree contains only the three input files and the
locked installation. Run `node controller.mjs vectors` in the candidate
directory to check the selected client operations before freezing the
mount. Check records and consumer callbacks from the repository root.

```sh
mix pkg wotex-matter test --no-start bin/installed/independent/records_test.exs \
  bin/installed/independent/fabric_trace_test.exs
```

Keep the subscription floor at zero. Each changed report needs an
authorized light read from the right fabric in this bridge generation.
The trace rejects unexpected writes, approvals, stale identities and
unmatched callbacks. On recall, check that the reading and its data
version stay unchanged. Supply separate host feedback, then verify the
new value and version on both fabrics.

After removal, check the remaining controller's fabric count. Let the
old controller probe while it still has its local session. Only a
completed negative probe permits the peer to disable reconnects and
disconnect that session. Check that the session is gone, verify liveness
on the surviving fabric and close the old controller without opening a
new interaction. Reopen the saved controller before looking up its peer
after bridge restart.

Run each id from `WMA10-T1` through `WMA10-T5` in **both** modes, one
fresh container per invocation. Use the same isolated network with two
controller processes and one bridge. For example, run the first case with

```sh
elixir /harness/installed/independent/run.exs normal "$CONSUMER_PIN" "$PEER_PIN" WMA10-T1
```

The sequence has 180 seconds and a further ten seconds for cleanup.
Controller stores and the one-use commissioning window live on private
tmpfs. Only explicit reopen steps keep a store. Check the final record for
the requested case, the two approved measurements, a matching count of
non-host observations, a passed outcome and joined cleanup. Reject any
missing case or nonzero exit. Destroy the container and volumes even on
timeout. The vector and record checks alone establish no interoperability.
