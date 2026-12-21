# Protected block transfers, December 2026

[WCO.08](../specs/WCO.08-native-build-and-software-evidence.md) version 1.9.8
was exercised at commit `69cddf9cc1d91668d15f9b7d6d565317fe94298b`, directory
`packages/wotex-coap`, tree `2a5aef571ddf9dcb3d3a77a0617efa68578be2ac`. All four
runs used AArch64. Linux ran Debian 12.15 on kernel 6.8.0-147-generic in a
disposable VM. These results cover software peers on loopback.

## Regression and control

A 1 MiB protected upload on the prior worker timed out on macOS. A fresh
run of that worker passed. Repeated diagnostic transfers reproduced stalls
in both directions. The client sent a continuation with the same Message ID
as the peer's outstanding separate response before acknowledging it. Opposite
directions may use equal IDs. The new guard works around the pinned peer's
queue handling without rejecting a legal response.

The large-resource fixture in `test/native/oscore_worker_exchange_test.c`
sets the server's allocation cursor so its first separate response takes
the client's next default request ID. The original worker timed out at the
start of the body. Advancing the peer to the adjacent control ID passed.
With patch 0011 the aligned case passed against the original peer. The Linux
worker exchange also passed with AddressSanitizer, UndefinedBehaviorSanitizer
and leak detection. A separate diagnostic run completed 35 upload/download
pairs across five sessions. The four results below come from clean builds
with the ordinary, uninstrumented suites.

## Software checks

Use a fresh absolute directory for each build. The software run consumes
its own build directory. The Linux execution stage had no external network.

```sh
mix wotex.native.build --package wotex-coap --workspace "$native"
mix pkg wotex-coap wotex.software.build --workspace "$software"
mix pkg wotex-coap wotex.software.run --workspace "$software"
```

| Platform | Elixir | OTP | Passed | Run time in ms |
| --- | --- | --- | ---: | ---: |
| macOS 27.2.1 | 1.20.2 | 29.0.4 | 57 | 87933 |
| Linux | 1.20.2 | 29.0.4 | 57 | 67166 |
| Linux | 1.18.4 | 27.3.4.18 | 57 | 67483 |
| Linux | 1.18.4 | 27.3.4.15 | 57 | 72513 |

Each run selected nine test files, seed zero, 22 scenario IDs and 61 runner
source files. The same-stack libcoap peer exercised the protected 1 MiB
upload and download in `test/interop/oscore_test.exs`. The independent
Californium 3.14.0 cases in `test/software/independent_oscore_test.exs`
exercise their own block sizes. Neither peer supplies physical evidence.
The run records report no retained process groups, peers, UDP ports or
session, context, subscription and store locks.

## Checked identities

The checks matched 43 native inputs, ten patch digests, the worker and
server binaries, twelve fault executables, the independent peer, the Mix
lock, the DTLS fixture manifest, and the length and digest of each test log.
All 20 native and 29 software step logs matched their recorded sizes and
hashes. The build accepts the documented status 1 of the `coap-server -h`
feature probe. The suites exited successfully.

| Shared input | SHA-256 |
| --- | --- |
| libcoap archive at `2dae53cede20d30fda9a243b7ebc4472ee1871bf` | `62c4a0614af099701b6f2aac6c97bc8d22031acf71e6b15875cc5ca2f68620f0` |
| Native source manifest | `548d0ca78dc9016f2d41d5be82a07c9e3a820e8538bae96a0e6e0484ce1c6d2d` |
| Patch 0011 | `683d6476e748078c697245af18af37c79d7f2b09d7ebdd03bcc97dd6f4f03fad` |
| Patched `src/coap_pdu.c` | `bb83c836e44ca410498513713922b88b1898bf1e85787b536b3fdf21fd02a200` |
| Runner source set | `5506b3103d5246cafa5ba5cdc99ec72d97646021c4c7572020fe4993c784db67` |
| Californium JAR | `0bf82d45791eeebbf9d781d0e66f47ddafe67ba36984a432771127f1ee6dd7d5` |

| Platform and OTP | Record | SHA-256 |
| --- | --- | --- |
| macOS 27.2.1 29.0.4 | Software build manifest | `f6a7563214c6419c6cad62be693cda2b3ba5b6e0ce5eb09f863bec9b2d22c096` |
| macOS 27.2.1 29.0.4 | Run result | `f1da5e907f08c6e85bce1a5979d170a665064d7beb531ee2c6e14b09f40f4001` |
| macOS 27.2.1 29.0.4 | Test log | `e01d70408bc370a878c23c9fcfab97b1cd914d799d8dad1ac2314258655f8ab4` |
| macOS 27.2.1 29.0.4 | Worker | `c014785f6461f82e94b52e5b4daa15ad11748da5c3889bc859e91a476a74d536` |
| macOS 27.2.1 29.0.4 | Server | `89df6c03c1d47587e8879e30c89156033c5705a6b60a683571bdec1d5ce21da6` |
| macOS 27.2.1 29.0.4 | Worker exchange | `2d907354dc0c7b1968d9d770a98cea3830a557f801e1c6a041e8a12011be8a22` |
| Linux 29.0.4 | Software build manifest | `d83aafee70a3a6f1b32098910f95887f1a66208a1e9cb9d4caa36e93a791e0db` |
| Linux 29.0.4 | Run result | `89283bc6f96448fecce92b71b6219a285fbfa57988c13abb82473238569d6b8b` |
| Linux 29.0.4 | Test log | `036c7ea9f2e82bf66f6caf3ef37f0a7e1130c99a702d49921721a488f181d9ee` |
| Linux 29.0.4 | Worker | `7e0f9f08b06f2dba56056ccf657cea7243b91c25d4a66e04cf5b0779f1c01347` |
| Linux 29.0.4 | Server | `f531048b8cdfb866a4f9fa79ce8a7a20d8283df20adad8db202d465af5212aed` |
| Linux 29.0.4 | Worker exchange | `9d9ea8be2981e1e73676641640364749ee46f31247e9717b2144f81a9fbe2cb7` |
| Linux 27.3.4.18 | Software build manifest | `374815ffb77ef2f98860a918110f0a9fc82b141d2867b234009c159aef0d4666` |
| Linux 27.3.4.18 | Run result | `da6e6d29858ad94238eb1f7f1905e48b29602901b953daba3047923e7d9b36cb` |
| Linux 27.3.4.18 | Test log | `639ed2847148fcf867e103217f3178bf453a32291b8c01ccd8e50dea314f72d8` |
| Linux 27.3.4.18 | Worker | `7e0f9f08b06f2dba56056ccf657cea7243b91c25d4a66e04cf5b0779f1c01347` |
| Linux 27.3.4.18 | Server | `f531048b8cdfb866a4f9fa79ce8a7a20d8283df20adad8db202d465af5212aed` |
| Linux 27.3.4.18 | Worker exchange | `9d9ea8be2981e1e73676641640364749ee46f31247e9717b2144f81a9fbe2cb7` |
| Linux 27.3.4.15 | Software build manifest | `36a792fdbf92ca5d13c3fc3de20ea7b10a4a2428a97786db45e8aa62f56900cf` |
| Linux 27.3.4.15 | Run result | `111147a51b1bdba6208f8a507f24d8ea4e543c76294e529aebada4fec8739940` |
| Linux 27.3.4.15 | Test log | `9f5a4d2d41c1c6777db739700961e10fa54b29d8032d13f17e3c01a6b9ffa6c6` |
| Linux 27.3.4.15 | Worker | `7e0f9f08b06f2dba56056ccf657cea7243b91c25d4a66e04cf5b0779f1c01347` |
| Linux 27.3.4.15 | Server | `f531048b8cdfb866a4f9fa79ce8a7a20d8283df20adad8db202d465af5212aed` |
| Linux 27.3.4.15 | Worker exchange | `9d9ea8be2981e1e73676641640364749ee46f31247e9717b2144f81a9fbe2cb7` |

This record covers the selected inputs and software results only. The
existing advisory decision in the source manifest is unchanged. Earlier
native receipts apply to their original inputs.
