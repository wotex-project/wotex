# Authenticated bridge software checks

On 2026-12-21 the [exposed bridge](../specs/WMA.09-exposed-bridge-server.md)
served an On/Off Light and a Temperature Sensor to two controller
implementations. The checks used `packages/wotex-matter` and its `bin/`
harness from commit `06fb93998750f4a8d15c55bf6f45effc07e60a90`, package tree
`a9ff24a300e59b683f5263d9374e3120ff132b28`. The Matter.js client covered selected interactions. The full
command and fabric checks used the same SDK as the server.

## Production process and SDK tests

A fresh source export ran `mix pkg wotex-matter wotex.software.build` and
`mix pkg wotex-matter wotex.software.run` with the same private workspace.
The target was `x86_64-linux-gnu` in Linux containers running under
translation on an arm64 host. The server used connectedhomeip v1.6.0.0 at
`250a9e6c50ee2068107f3c4808b680f5f2925415`. The two manifests matched
316 source files. Verification covered 22 workspace files, 433 log
digests, both sets of bridge programs and the recorded advisory result.
The build records protocol interoperability as unexecuted. The separate
software run supplies that evidence.

| Input or result | SHA-256 |
| --- | --- |
| SDK archive | `83032f0c98b02c8c16defc6e70ebe288c127ef3661153feca32839fb65b33628` |
| Build base image, node:24-bookworm | `6dac556d980b7f0e5498d08f08cee0ca67798b4ad6c23964a9214920e67758d0` |
| Software sources | `29993904e58ff72e1c8f51198576c66001c9e33dc94ca43bb3cf55c7e3b9e2f3` |
| Generated bridge model | `dd8b1a870f1cfa89b609e70ff342e4f3d61525ae49bbbea27cf112d1bca0b671` |
| Native manifest | `c8a60f8a5cf33a02f3c1475623f8fc51cb9801584c5f4fc866b94ee5ad171fbf` |
| Ready workspace manifest | `f78dc0cbaecd043a593d2fc3c58fcebbfd747b7616aee2c5c95321856391c4a6` |
| Acceptance inventory | `c65c7ee501b6d9b59a65158d393a79e0fdecf2b6b7eb127d1609ee8a6223ce5e` |
| Software result | `fdf4cc98e89ec7fa08663fb4becec332d2de6f122dedd5e7ed354e027e8f74cf` |

Each build exercised 157 named SDK cases. The verifier compared the
recorded outcome of every case with its declared expectation, including
20 deliberate failures. The groups covered the server (42), commands
(11), production executable (26), lifecycle (15), process driver (33)
and receiver (30). Separate codec checks covered 85 argument cases,
13 requests, eight results and the observation fixtures. Both ordinary
and AddressSanitizer plus UndefinedBehaviorSanitizer builds passed.

| Elixir and OTP | Mode | Seed | Elapsed seconds | Acceptance SHA-256 |
| --- | --- | ---: | ---: | --- |
| 1.20.2 / 29.0.4 | Ordinary | 451886 | 1378.2 | `0a7f52c700cc5dd7a5ec1bb8d6bf9bbd3e4a9075d5d4479919875c5ba3c5ddb7` |
| 1.18.4 / 27.3.4.15 | Sanitized | 766396 | 2103.8 | `c9e5d11b91d53c5c8f441156b0d3b284ee1dcc5787916df3d72af862ab10a861` |

Each runtime passed 439 tests, including all 44 required cases in
`test/support/software/acceptance.json`. The inventory matched 39
shared-SDK and five native cases, without duplicates or unexpected
entries. The hardware case was excluded. Each run checked its source
identity before and after execution and left zero owned containers and
networks.

## Installed packages

Builders ran `mix hex.build` in production with sibling paths disabled.
Two macOS builders produced identical archives. The Linux archives had
different outer bytes. Independent extraction checked each outer
checksum, rejected duplicate paths and compared file bytes and modes
with the same Git export. Each row gives the directory under `packages/`.

| Directory | Files | Loaded modules | macOS SHA-256 | Linux SHA-256 |
| --- | ---: | ---: | --- | --- |
| `wotex` | 29 | 18 | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` | `baf76ef1aec86ce4968bc55939375a74cc6e8a17ff5453bec9aab22b1aa7a9c8` |
| `wotex-runtime` | 51 | 49 | `bbfb52c32add7b1be7e55e205e05f14a5be85cd68cd3e6f72ad95ea49de85443` | `6486f3873fec9bb7cf945e7eafa50648391b9e6bd2e3eb753fc293bbc2780766` |
| `wotex-matter` | 305 | 62 | `6f8909f944f139c1ad73cf9266fc6ab6391c1ddb8e19226bf16193634a5c7f61` | `04d89d5c2aac48600e4a0bb358b573b791f2147d7f00f0bc9703052bf5764c9d` |

Three arm64 environments ran `mix pkg wotex-matter test`,
`bin/archive_members_test.exs` and `bin/check_archive.exs` against their
local build and both pinned sets above. macOS used Elixir 1.20.2 on
OTP 29.0.4 and Elixir 1.18.4 on OTP 27.3.4.18 with Hex 2.5.1. Linux used
Elixir 1.20.2 on OTP 29.0.4 with Hex 2.8.0. Each passed 395 package
tests with 45 opt-in exclusions and four archive checks. Each of the
nine installations passed all six synthetic bridge cases, including
stable endpoint histories, policy, credit, expiry and receipt ownership.

The [live installer](../../../../packages/wotex-matter/bin/installed/live/installed-bridge.md)
used the macOS set. It checked the lock and every shipped build input
before extraction. Controls refused a missing lock, changed tests,
unexpected or duplicate members, invalid paths and checksum changes.
Changing any one of the six external pins stopped installation. A changed
installed measurement stopped execution before activation.

The offline consumer ran on Elixir 1.20.2 and OTP 29.0.4 in a Debian
Linux amd64 image with ID `sha256:d527063241e0b2f06e62b0792a33fc057b6e4ed5321c388b15816812c8afa673`. It checked 294 installed files,
including application resources, modules, lock and test inputs. All three
packages stayed passive. The harness checked their exact source and load
paths. No checkout was mounted. A second verifier matched all 385 archive
members, the measured installation and the eleven projected workspace
files, including both manifests and both public test roots.

| Consumer or program | SHA-256 |
| --- | --- |
| Offline dependency lock | `f0d057b664755329c58f06df3df46c4c178b314c40e1d3fba677ec1d17de6219` |
| Installed consumer | `0bd599d6829b1257d608fdaa60a765b62867740d18bd31a878739e5291d13d98` |
| chip-tool | `50f26c00a3ff5e31b52328ec2bfbc94e302820be20ba40d2e96cc07b41ceffef` |
| Controller | `9390f4fcfb6b1a82bfaef0d18b5a6dced29b55150c367890efc57029e7fc7289` |
| Controller with sanitizers | `188370c7f016541a6d7159526e3ce810fc6e86a15d25d7c6321b924ec4d4c9e9` |
| Bridge | `7ce90bf2f4262f728d5cb02fad29a9836e6f86dab4651ffafbcad17e5e2536f4` |
| Bridge with sanitizers | `dd909595d80f79837742e0521f1a292a8af4a9603f688a431c5b87b961d85112` |
| Test material helper | `70ef44eb1a0eadf9aa7957db4889fd1eaec4edb111f4b7fd187e21c6b9f6e8e1` |
| Test material helper with sanitizers | `b038db235b4c23cfdf9a569b495cf8c8f98002f29b3bb024d4d760d9139fb40c` |

## Live interactions

Each row ran unprivileged in a fresh internal network with private
temporary state, a read-only root and read-only inputs. The second
pass limited the IPv4 ephemeral port range to 41000–41031. For each
startup the test compared the Linux time namespaces of BEAM, its
children and the live bridge process. It verified the Port owner and
OS process on both sides of that comparison. The clock evidence is
specific to the checked kernel `CLOCK_MONOTONIC` source.

| Controller | Build | Ephemeral ports | Cases | Elapsed ms | Receipt line SHA-256 |
| --- | --- | --- | ---: | ---: | --- |
| SDK | Ordinary | Default | 8 | 85655 | `63f64fc3000b3958f4a31f8823bbfadfac0e941ef8af3719d0a9fe578cb5a62f` |
| SDK | Sanitized | Default | 8 | 100206 | `7a1a342dde93a60f42a04369623f8abce484ffc7e6528bc78c74d0b8c3964bb4` |
| SDK | Ordinary | 32 ports | 8 | 85017 | `e07704af096de417027c35c53722393732b146fbddb349ab1dcbc95cfa65ca7c` |
| SDK | Sanitized | 32 ports | 8 | 103048 | `30e08b49b47e826d5ed7a73f86cfd9df9d567b193c5df57ea83aad24b92e81d8` |
| Matter.js | Ordinary | Default | 1 | 3980 | `b9960123caed16bd12d0a476612f9df832362904ff71178a022d150e08b09bcb` |
| Matter.js | Sanitized | Default | 1 | 5558 | `d40f60c1efb7e909767f072cbc08b207c7dd2246a9df09655b889cc95dffbd3b` |
| Matter.js | Ordinary | 32 ports | 1 | 4131 | `b8c2621621ffedcaa62ae706dee9b9c594b2a12910c792f3007217592c724ba5` |
| Matter.js | Sanitized | 32 ports | 1 | 5394 | `32605c61f6669458b88542f5c3b15d3a7938d2e27a7ae091699e5d4215e65889` |

The digest covers the public result line including its prefix and
excluding the line ending. All cases ran without exclusions. The
consumer rechecked its installation and reported zero native processes
after each run. Each container exited and its network was empty before
removal.

### Shared SDK

The installed consumer ran the following files from the pinned archive.

- `test/interop/exposed_bridge_test.exs` checked authenticated reads,
  subscription delivery, consumer denial and ACL rejection before
  consumer delivery. A deliberately delayed read failed, the worker
  exited without approval and a fresh read succeeded. The controller
  exercised all four writable child attributes. Killing the bridge after
  command handler entry left the effect unknown. Both stores reopened
  without commissioning. An authenticated sensor read preserved the
  principal, fabric, root and operational certificate in a new generation.
  Idle bridge loss left the controller able to answer a local probe.
- `test/interop/exposed_bridge_commands_test.exs` checked all 22 selected
  command paths, responses, explicit group keys, approved observations,
  two fabrics, isolated groups and scenes and root fabric removal.
  Recommissioning the same numeric identities required fresh authority
  and started with empty group and scene state.
- `test/interop/exposed_bridge_conflict_test.exs` checked competing writes
  against cluster data versions. A stale write failed before dispatch.
  Only approved changes reached the other fabric's subscription. The
  test checked cancellation across a later command.

### Independent stack

The [independent controller](../../../../packages/wotex-matter/bin/installed/independent/independent-controller.md)
used Matter.js 0.18.2 with Node.js 26.15.1 on Linux amd64. Offline
installation used the committed npm lock and disabled lifecycle scripts.
All 13 locked library archives matched their integrity values. A separate
measurement covered 27,518 files in the read-only installation. The
harness checked that identity before and after each run. A changed
controller pin and a changed installed lock each stopped startup.

| Independent input | SHA-256 |
| --- | --- |
| Controller script | `c32dd832ae32d73e64ee83c3eaf588ca24f3e2483e1847b3264c57eb6b1df387` |
| package.json | `125282a658bb3b185ab09b60f61f9c7e6fc81c765b7a70b87dcab8b934a320f5` |
| package-lock.json | `9da1578d950fc3bcc1ff091dd0dfb68900f1c225fde08a7994e7d99b5cf1d61e` |
| Node executable | `6ed25b3b5f44fc7cc4802bd4e71535b0a55a0b693f4d60c7f134b0ee06042a33` |
| libatomic.so.1 | `107ab9f7661a1c47cddfb5cd1def99ec537a50a9a537fbe38cdde1b34b8ba280` |
| Measured controller installation | `b04b6f1b36d155074a2cd52921f83847d36d10cbaff92bf1e88b342211408f6d` |

The isolated client used two development roots with remote lookups
disabled. The fixture required exactly the informational findings
`CertificationTypeTest` and `PaaTrustStoreTimeMismatch`. This trust
decision applies only to the development fixture.

After commissioning, the same CASE principal read the light and sensor.
The subscription reported false, then true after an approved On. A fresh
read matched the changed value and data version. A policy refusal of
Off produced `UnsupportedAccess` (0x7e) without a handler call. Restoring
permission preserved both value and version. After local subscription
closure, a new Off succeeded, a fresh read returned false with a new
version and the client received no further report during 300 ms.
That last interval measures client delivery only.

## Limits

These results cover the finite [software profile](../plans/exposed-bridge-profile.md).
They leave physical effects, household controllers, platform distribution,
installed-host approval and certification unqualified. A passing protocol
response does not authorize an operation or establish a physical change.
