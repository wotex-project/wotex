# Installed BlueZ on Linux AArch64

On 2026-12-20 the source and offline deployments of the production host
gave the same results in all seven [B06 cases](../specs/WBL.07-native-backend.md#wbl-b06-installed-bluez-comparison).
The installed consumer also passed the [B07 update and restart checks](../specs/WBL.07-native-backend.md#wbl-b07-installed-update-decisions).
Keep the existing host selection. There was no independent cost target,
hardware, system bus or production signing service in this experiment.

## Fixed inputs

The input commit was `5cf113e5faa871e9af33fffe29698bb135b86304`.
The package was `packages/wotex-ble`, Git tree
`c67c644d03994e34b453bbafd7ec24e0c01e8d1e`, with `mix.lock` SHA-256
`f0d057b664755329c58f06df3df46c4c178b314c40e1d3fba677ec1d17de6219`.
[WBL.07 at 1.3.1](../specs/WBL.07-native-backend.md) defines the B02
version-one protocol with `bluez-native` revision
`2123ab772fbe97d1369fc9e179ea87c3469cf98f`. The installed consumer
used Runtime admission and lifecycle 1.2.0. The private
`wotex.ble.private-gatt` descriptor, `wotex.ble.gatt` API and
`bluez.private` binding were all version 1.0.0.

Follow the [installed procedure](https://github.com/wotex-project/wotex/blob/main/packages/wotex-ble/test/interop/provisioned/README.md)
with the [frozen workload](../../../../packages/wotex-ble/test/interop/provisioned/installed/workload.json)
and [Linux tools and system inputs](../../../../packages/wotex-ble/test/interop/provisioned/assembly/linux.json).
All consumers ran in isolated Linux AArch64 containers on kernel
6.8.0-147-generic, Ubuntu 24.04, Elixir 1.20.2 and OTP 29.0.4. The
GDBus peer ran separately with Debian 12, GIO 2.74.6, G++ 12.2.0 and
GNU ld 2.40. The independent peer exported a private fixture using the
BlueZ interface. It did not run a controller.

## Source and offline deployments

On the target, run `mix wotex.native.build --package wotex-ble --workspace "$NATIVE"`.
The B01 build used GCC 13.3.0, GNU ld 2.42, CMake 3.28.3, Ninja 1.11.1,
libdbus 1.16.6 and nlohmann/json 3.11.3. It took 47.286 s. Repeating
the command verified reuse. With the resulting selectors, the command
`mix pkg wotex-ble test --warnings-as-errors --only interop test/interop/native_host_test.exs test/interop/native_bus_test.exs`
passed 41 tests.

Run the B06 assembly command in two empty workspaces with networking
disabled. Each verified the repeated bundle, loader closure, cache
adoption, reuse and negative controls. The two assembly records matched
byte for byte. Run the two staging commands with separate empty volumes.
Staging took 0.858 s from source and 0.410 s from the cache. All ten
files matched. Each deployment passed before and after 25 separate
refusals. Six changed the pin, user, resource ceiling, loader environment
or mounts. Nineteen changed a file, mode, owner or directory inventory,
removed the guardian or substituted a link. No modified volume became a
launch input.

| Identity | SHA-256 |
| --- | --- |
| B01 manifest | `dcb449e74b4a93db091cbbb8d905800d4522438515b4b82a4090c56484b4a785` |
| Build | `8f84a49665e8390addec26748f5841e6101170988969fdc7fa90c548e54bb4dd` |
| Payload | `948a815fe62326b7196005543eeca23b203ebd45d1b96a046fb88a38c4d99eae` |
| Payload manifest | `30d45dcec71713f12484e1d2673f4d6015d4f3e2b9814204e61ca79ec8bf3a32` |
| Loader closure | `60e94e919d88109b43d59aa95904e44e26a46d5503d4971d41b25247f9575f4b` |
| Transport | `4a27a489b97e35c643647fb391c065c915b7b14bcdef6a09f2d57a6ced77edc1` |
| Assembly | `a6b0d42fbf4c4894994a28db1579351c132065eb686bd5665ddba6a0438309e0` |
| Workload | `15825fba9137ed869fdc3098ace547597b933dc3b39a9b21022d7eea0b079d59` |
| Descriptor | `6ea307103ff59449d48261a551f9ff0199ee261acfc30ae55a80a7ed53f63458` |
| Allowed configuration | `356b207cee16e0ce5e1081c78e359260a5c263ab50e88cecdc6ee377f4bf20d4` |
| Public dependency lock | `aaaf7542e62e3f279cfbc5b18e56affdee67007a3d9f3d95afdc8001196352df` |
| dbus-daemon | `dec703d673ec075ff5c8fdd44ef441181989925928ae0f421097bec593350bd7` |
| wotex-ble-guardian | `f08b1c49d50f6e58779cd16fdc9380ecfad2d0821abbedf2f4759c2b484e09df` |
| wotex-ble-host | `5068e2025da4cbf46b27b2d3a59b70f56e1500045be82dcb24c8733ac5805796` |
| libdbus-1.so.3 | `4d3fc26e5ec4ca4dd206269378b1e48a035f53c616ac94dc325685636715e4fa` |
| GDBus peer | `7b07f8e4bdaf67b280d1218cd644b683eddc5a083ab2051e13d45ad0b7f2f038` |
| Sanitized GDBus peer | `e912ebd2e49c0d294b3006036cce7c4a154650d10d6612e79eebb52d81fd9fce` |

## Native instrumentation and virtual controllers

Using the same B01 workspace, select `sanitizers` and `leak_audit`
in turn with `WOTEX_BLE_NATIVE_LANE`. Supply the workspace and libdbus
source and build selectors. Each lane passed the following 99 tests.

```sh
mix pkg wotex-ble test --warnings-as-errors --include interop \
  test/wotex/ble/native_{frame,credit,bytes,output,pages,reports,custody,guardian_startup,command}_test.exs \
  test/interop/native_bus_test.exs
```

The [virtual-controller fixture](virtual-controller.md) built a separate
Debian AArch64 guest. Run `mix pkg wotex-ble wotex.software.build` and
`mix pkg wotex-ble wotex.software.run` with the same explicit
`--workspace` argument. The guest used BlueZ 5.85, Linux 6.1.0-53-arm64,
GCC 12.2.0 and QEMU 7.2.22. Elixir 1.20.2 on OTP 29 passed 16 tests
in a 209.472 s lane. Elixir 1.18.4 on OTP 27 passed the same 16 in
a 285.576 s lane. Both left zero owned containers, pending controls,
registered agents, notification sessions or connected peer. All 375
source files matched the commit. The 20 recorded build artifacts and
13 evidence files per lane matched their hashes.

| Guest input or result | SHA-256 |
| --- | --- |
| `software-manifest.json` | `c2ff92c8653a286900a770506ced2521b2d7819b0758851910a9eddb219b844a` |
| Guest native host | `36cd45e0f6e48f4da3866eb6e4b4861952b8a932e28324c96a45a8f7f95a664a` |
| `result.json` | `a86db22e332a1f5dd46aaae60d1d6b533244aa93351a7f98e28bb4354db7676d` |

## Offline installations

Each builder ran `MIX_ENV=prod mix hex.build --output` with an explicit
output path and sibling paths disabled in each package. The Linux builder
used Hex 2.8.0 and the macOS ARM64 builder used Hex 2.5.1. All six
checksums and inner archives verified. The 29 Core, 51 Runtime and 103
BLE files in each set matched the committed files by path and bytes.

| Input | Linux builder, SHA-256 | macOS builder, SHA-256 |
| --- | --- | --- |
| Core archive | `baf76ef1aec86ce4968bc55939375a74cc6e8a17ff5453bec9aab22b1aa7a9c8` | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| Runtime archive | `6486f3873fec9bb7cf945e7eafa50648391b9e6bd2e3eb753fc293bbc2780766` | `bbfb52c32add7b1be7e55e205e05f14a5be85cd68cd3e6f72ad95ea49de85443` |
| BLE archive | `a8da2173d2663e145f1eaaebd7dec29879e653e1f13418c224232102044c7673` | `ad2208f708d6b3c99ec90c6a19210c2b3f797ebaf9c165a786fc591d76a17d5f` |
| Module bytes | `431cb2afe348d4fcf42264a38173328b0d3aece491817d7bd4928bc2ad8aeb88` | `b671f8e0d35fa115fa859050ba5da1ad7563e9f468f7abc44fc2ea9062b71a33` |
| Installation | `5f924d146d99fcb1a53c5863b23645b3b6a6b89139607d555e7717a449b11a79` | `11147dceb210d6f8835581db4897e88721cad580ced617df189683e2123ea0b9` |
| Test decision | `ac20898d850ef219ec803d4a288045b9c4cfcf8a2ebbfbf49096d59680264e72` | `80476cc67028ab1d27e84b56e52002648b287eddc03ed4ff6d443539fc61bead` |

The installed procedure compiled each set once in a new networkless
container with the same four locked public dependencies. The Linux-built
set took 5.035 s and the Mac-built set 5.070 s. Each included 279 BEAM
modules. The installation digest includes file identity and modification
time. Compare the before and after values **within** each installation.
No replacement recompiled the host, changed an installed module or
altered the lock.

## Local pins

Use the approved decision for each installation with policy `isolated.1`
and trust `local.1`. The two disposable decisions expire at
2026-12-21 07:23:45 UTC. Each retained eleven advisory queries and their
responses. The Ubuntu source queries returned 30 matches. The unscoped
`dbus` name query returned 73 matches and `nlohmann/json` returned none.
These counts do not establish applicability. Both decisions covered
only the isolated software check, with no exceptions. Distribution
remains blocked pending maintainer review.

Each row used fresh private buses, a new peer and a new consumer process.
Before each valid start, three other consumers refused a wrong pin, an
expired decision and the other archive set without starting the SDK or
reaching the service. In the sanitized rows the **peer** used
`-O1 -g -fno-omit-frame-pointer -fsanitize=address,undefined -fno-sanitize-recover=all -no-pie`
and leak detection. The deployed production host was unchanged.
Open times cover seven successful opens per row. Resident memory is the
range sampled at those opens. Peak memory was outside this measurement.

| Builder | Deployment | Peer | Open ms, min / median / max | Host KiB | Guardian KiB | Seven cases, ms |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| Linux | offline | sanitized | 18 / 19 / 21 | 4236–4252 | 1212–1228 | 3641 |
| macOS | offline | normal | 14 / 16 / 19 | 4248–4252 | 1212–1228 | 3558 |
| macOS | source | sanitized | 15 / 15 / 17 | 4240–4252 | 1220–1228 | 3549 |
| Linux | source | normal | 25 / 28 / 32 | 4248–4252 | 1212–1228 | 3895 |
| Linux | offline | normal | 20 / 24 / 30 | 4236–4252 | 1220–1228 | 3724 |
| macOS | offline | sanitized | 18 / 19 / 20 | 4236–4252 | 1212–1228 | 3617 |
| macOS | source | normal | 17 / 18 / 19 | 4236–4252 | 1216–1228 | 3604 |
| Linux | source | sanitized | 16 / 17 / 19 | 4244–4252 | 1208–1228 | 3581 |

Every row had 48 observations. The peer saw 25 object enumerations, one
property query, four reads, two write requests, one write command,
four notification starts, four stops and seven sender departures.
The independent Port trace saw nine launches. Two discovery denials
never reached the service. A denied grant started no program. All 56
successful sessions across the eight rows had the expected seven host
and three guardian executable mappings and confirmed local retirement.

Losing one of two owners left the other usable. The peer held a write
reply after accepting the mutation. Loss of that generation preserved
`effect_unknown`. The new read remained pending when the old reply
arrived. The replacement test refused a live switch, observed a gap,
kept a failed candidate stopped and admitted generation five only
after release. No retired handle or notification crossed the gap.
Every case ended with zero owned processes, senders and subscriptions.
All peers exited successfully. Both private daemons stopped after
each run.

## Signed decisions

After the comparison, we ran the B07 operator and consumer commands in the
installed procedure. Each row used its own fixed test root, clock and
version store. Two ephemeral Ed25519 keys signed the target. The operator
alone could write the authority volume. The consumer checked the root,
both signatures, target, scope, decision, descriptor, version and expiry.
It refused missing trust, interruption, replay and rollback. Installing
`targets.2` invalidated the old session and a previously admitted open.
Both required fresh admission. The current consumer retired the old
generation before the second open.

| Builder | Deployment | Public root SHA-256 | Version-two receipt SHA-256 |
| --- | --- | --- | --- |
| Linux | offline | `1da72be9a25af16d3169d0d9663faad0b6ec92858b6a2f6f6ce0ad5fe111065d` | `e1d3cc07f6f19d08fa9c7dd35cd088cf9b28d25b2cbbb8c7a48d344929cca681` |
| macOS | offline | `ef32ac34156a0d330728e14886c1c88beed40f16599b5e50d832ecf62fd2f064` | `9d92268ab90a25b8b2f17aff815497bd2f43b225b83f2acd3fc621fca03ec82c` |
| macOS | source | `fe369bf185df16181017d0cdc73d66d8f8673dd6f8fca6510efd71b8a4daeede` | `f9eaf0e90c12b2e6fc4f4813f6bd1e9399fa50b65c3a472891359331b967e1f4` |
| Linux | source | `78b5f4f4280f456b8704c3c404673a93312cc826f2776812471e3c86b86904fd` | `7a41dc309591a7a788e292e690e90540332d6f02fec90282a88ad9ef8a2e1d75` |

The second receipt matched after each fresh process restart. Every row
had two opens and two reads before restart and one of each afterward.
Revoking a signer prevented further work. No writes reached the peer.
All twelve generations confirmed local cleanup. Each restart used a
new instance identity. No reusable signing material belongs to this
record.

The SHA-256 of the eight unmodified `BLE_COMPARISON` output lines in
table order, including each LF, was `04b163fe62af9c9ed23336c385baa417c763b6842e526547da06efe56b529e2b`. For the eight
`BLE_UPDATE` lines in table order, advance before restart, it was
`64edd0842b6be495056d5547cc29793cc003843a33d9d73a2c54e1cc916da6ba`. These identities distinguish the measured runs. Future
runs have new processes, times and test roots.

These results apply only to the named deployment and private service.
They do not establish independent adoption, physical GATT behavior,
installed system permissions, other targets, production trust, rotation,
power-loss durability or release readiness.
