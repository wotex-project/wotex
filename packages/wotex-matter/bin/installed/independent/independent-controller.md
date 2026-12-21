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
