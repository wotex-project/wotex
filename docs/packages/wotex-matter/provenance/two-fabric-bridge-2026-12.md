# Two independent controllers on one Matter bridge

On 30 December 2026 two Matter.js controllers commissioned the same
software bridge on separate fabrics. All five [WMA.10 cases](../specs/WMA.10-independent-bridge.md)
passed with the normal and sanitized bridge builds. The checks covered
an On/Off Light at endpoint 3 and a Temperature Sensor at endpoint 4.
They used `packages/wotex-matter` and its `bin/` harness at repository
commit `5032335caa74d32fa59e7ea63be3b2aff414eeaa`,
package tree `920264407628ff9fb73361e43630e82fb5dbf1d5`.

This is evidence for the [finite server profile](../plans/exposed-bridge-profile.md).
It does not qualify a radio, physical device, ecosystem controller,
deployment or certification. The two independent instances use the
same Matter.js implementation. The SDK controller and the earlier
[single-controller result](authenticated-bridge-2026-12.md) have separate scopes.

## Independent observations

| Case | What the controllers and bridge established |
| --- | --- |
| WMA10-T1 | Two separate roots, principals and stores reached the same endpoints. The ACL refusal stopped before policy, and a distinct policy refusal stopped before handler entry. The first client could still read the light. |
| WMA10-T2 | With a zero minimum reporting interval, stale StartUpOnOff writes in both directions failed without entering the handler. Each fresh write reached it once. Writing the same value again preserved the data version. Local cancellation on one side left delivery to the other intact. |
| WMA10-T3 | Group 7 and scene 1 held distinct state per fabric. Recall left the previous light value and data version in place until the fixture supplied a separate observation. Both clients read back the approved changes. Removing the first membership and scene preserved the second. |
| WMA10-T4 | Reopening the stores preserved endpoint identity. The surviving controller observed 2, 1 and 2 fabrics. The removed controller's bounded probe failed before local disconnection. The replacement, using the same numeric identifiers, needed new approval and inherited no membership or scene. |
| WMA10-T5 | Interruption during dispatch left the outcome unknown. A separate read after reopening did not resolve or repeat the interrupted operation. Idle loss and malformed controller output exercised separate cleanup paths. |

The two-controller harness compares step records with the bridge's policy,
handler and observation trace. It treats subscription reads separately
from writes. The direct registered-cluster tests also exercised immediate
and delayed recall without new feedback. They checked the data version
before and after a separate observation.

Each case used a fresh internal IPv6-capable Docker network, a private
process namespace and temporary stores. The installed consumer, controller,
bridge and harness inputs were mounted read-only. Commissioning used
the two selected development trust roots offline. The
[controller procedure](https://github.com/wotex-project/wotex/blob/5032335caa74d32fa59e7ea63be3b2aff414eeaa/packages/wotex-matter/bin/installed/independent/independent-controller.md)
describes the two permitted test findings and the preflight measurements.
The bridge modes select different executables. The client stayed the same.

## Installed inputs

The harness installed three locally built archives from the source export.
The builders used `mix hex.build` with sibling paths disabled. A separate
measurement checked the consumer installation over 294 entries. Changing
one of the three archive pins, revision, tree, workspace, installation
or peer identity stopped each of eight negative trials before the test.

| Package under `packages/` | Loaded modules | Archive SHA-256 |
| --- | ---: | --- |
| `wotex` | 18 | `3e1a765f87af726072550ce1436eb9c22409fcd3f9879e5d054decff2525ea65` |
| `wotex-runtime` | 49 | `039d6fd0c730276be3a38994db5b1c58d58998ede216ddee2f3a7dae15fed346` |
| `wotex-matter` | 62 | `03ea949ac9f465116e17c6a3facfd925b94a120bbb10aada8283e958aaa0c7b2` |

The installed consumer ran on Linux x86-64 under translation on an
Arm64 host, using Elixir 1.20.2 and OTP 29.0.4. The independent
controller used Matter.js 0.18.2, Node.js 26.15.1 for Linux x64 and
Debian 12 `libatomic1` 12.2.0-14+deb12u1. The peer measurement includes
the controller, its installed dependencies and the two runtime files.

| Input | SHA-256 |
| --- | --- |
| Installed runtime image ID | `cbcb0400f59a03ca7e5be611fa17c64ec0d7ae430e45b858af23dfb649a1ae05` |
| Consumer lock | `f0d057b664755329c58f06df3df46c4c178b314c40e1d3fba677ec1d17de6219` |
| Installed consumer | `7309ce393b610258c51154b9b6e42733466c9ee8bb646891950da581484225f8` |
| Peer | `dc2907ca190b32abf8fb1e5339e27449ab523cce35d45f698ca47ef21de42b5a` |
| Controller script | `a9ac66223203d48cb4aea2602a79567f1f5cf2828da26adb1167122289205f27` |
| npm lock | `9da1578d950fc3bcc1ff091dd0dfb68900f1c225fde08a7994e7d99b5cf1d61e` |
| Step inventory | `643998e2a154145b5e5367cfd0abed43d44bfa7a59acaec69e619056f592b931` |
| Normal bridge executable | `29852de66fcb709efc4424c5b7491268add2992945fe735db41f4d3b87dcbc57` |
| Sanitized bridge executable | `bec4f896a76dd687f297157fe40c2dcdebc87331ccf4a2b43bdeca5dfe0f3af5` |

## Installed results

For each case, run `bin/installed/independent/run.exs` with the mode,
the two independently retained pins and the case id. Omit the case id
for the single-controller baseline. The [live SDK procedure](https://github.com/wotex-project/wotex/blob/5032335caa74d32fa59e7ea63be3b2aff414eeaa/packages/wotex-matter/bin/installed/live/installed-bridge.md)
checks the same installation separately. The table gives elapsed time
in milliseconds and the SHA-256 of the entire result line, including its
`INDEPENDENT_BRIDGE=` or `INSTALLED_BRIDGE=` prefix and final newline.
Only the two-controller cases emit a step count. Every invocation exited
successfully with no remaining native processes. No test network remained.

| Case | Bridge | Tests | Steps | ms | Result SHA-256 |
| --- | --- | ---: | ---: | ---: | --- |
| WMA10-T1 | normal | 1 | 15 | 7083 | `5ef3aac539e8ed65bf1dd6d6554076fac0a573589e9e054540fc0d06e383f07c` |
| WMA10-T2 | normal | 1 | 29 | 7009 | `e2d80b54a22139dc0da2661beb3bbc98061c3cd6c1723c262533fa84052de589` |
| WMA10-T3 | normal | 1 | 34 | 6459 | `5bb8748b07826a7150421f6f10e95aee94c4a78e273ef25377c3aa7f9aca2387` |
| WMA10-T4 | normal | 1 | 48 | 18273 | `0c7c239d3ad2b4849aa0bad0bb12d7971aa4e02696e699f15a6d695719759de7` |
| WMA10-T5 | normal | 1 | 18 | 25653 | `82f1b4ce6f634a405a80eaaec4999d3ac81f4f6f678f6e19063e9958c650b96b` |
| Single controller | normal | 1 | — | 4087 | `5aa671f6e1f85a775482de0ec2b9d71c173a6b5982919d2f1b6f707438636e02` |
| Shared SDK | normal | 8 | — | 89658 | `53548a9f09a87b6c3e18e4dca7f6f91acd1c70777ae262ea8fa2b576c775422e` |
| WMA10-T1 | sanitized | 1 | 15 | 8068 | `e79c931bce50404aff4e595c91aec1cbd000f76846f67a0024c6b74714f58982` |
| WMA10-T2 | sanitized | 1 | 29 | 8776 | `16f21cd4ad7b34bbefe5aa01f95114d461aa2fabeb94af102c2c8a151b57b4f4` |
| WMA10-T3 | sanitized | 1 | 34 | 8884 | `41f6277bb1e6f7a7c50a413508a145af99058f8e17de45d585acc02a09ed8560` |
| WMA10-T4 | sanitized | 1 | 48 | 20235 | `baa1f28512acde6cc799f0b406cf2935781bfc87ba421bfb253ac65b34f6c9cc` |
| WMA10-T5 | sanitized | 1 | 18 | 30428 | `47d4377b9fa056200e9b774d51d20a46a5473e1b897e9b247ef0300bf7a4cb19` |
| Single controller | sanitized | 1 | — | 5620 | `595641927fcf105a6ffc11bd2451b5e17ce0eba0065a48587d366df754eeb8b3` |
| Shared SDK | sanitized | 8 | — | 102836 | `ccabd9d38f5e63aee2ac1af39dcb1ea2691f6928489da98d573643056c5c36f1` |

A separate repeat of WMA10-T2 in both modes and thirteen further
normal runs each returned 29 records and joined cleanup. Including the
table, 15 normal and two sanitized runs passed. They exercise immediate
reporting under different schedules. They provide no timing guarantee.

## SDK build and runtime matrix

The [software procedure](../plans/exposed-bridge-profile.md) used
`mix pkg wotex-matter wotex.software.build --workspace ABS` followed by
`mix pkg wotex-matter wotex.software.run --workspace ABS` on the same
private workspace and fresh export. The source run used the local
`wotex` and `wotex-runtime` siblings. The native target was
`x86_64-linux-gnu` with connectedhomeip v1.6.0.0 at
`250a9e6c50ee2068107f3c4808b680f5f2925415`. The build checked
318 source files, 22 workspace entries and 433 log digests. Both SDK
builds returned the expected outcomes for all 157 cases, including
20 deliberate failures each. The native build records the advisory
check separately from the later interoperability run.

| Input or result | SHA-256 |
| --- | --- |
| SDK archive | `83032f0c98b02c8c16defc6e70ebe288c127ef3661153feca32839fb65b33628` |
| Build image, node:24-bookworm | `6dac556d980b7f0e5498d08f08cee0ca67798b4ad6c23964a9214920e67758d0` |
| Software sources | `6c837d6e821d7f15d98bd36619ea1de72dabc55042fc7b625f4323377bfc9a8d` |
| Bridge model | `dd8b1a870f1cfa89b609e70ff342e4f3d61525ae49bbbea27cf112d1bca0b671` |
| Native manifest | `93da777924b05ffbf37ff154624b144d00182c3f6562808f63bc1de653d91081` |
| Workspace manifest | `5bd74f7515a4bc6a8403bfcaeee8969d66a008429841eccfd4f1bc2ce9c8bbd8` |
| Acceptance inventory | `c65c7ee501b6d9b59a65158d393a79e0fdecf2b6b7eb127d1609ee8a6223ce5e` |
| Current BEAM image | `5858ed10da646c8d82a049d2c8c23ccb29c4ecedeb04e96414be3253609689da` |
| Minimum BEAM image | `473f77ee88977dc8cc5d05fb91080a308be86be3fc27d50aef9a837d07c8268b` |
| Software result | `646a538049f478aeade87739e9529c08d293b7be79d9ddd86897989f709185a1` |

The first full run at this revision failed. Its minimum runtime exceeded
the executable deadline on a one-shot controller read in
`test/software/native_oneshot_stress_test.exs`. A fresh run of both
lanes on the same build and unchanged deadlines returned the following
results. The second run does not explain that first timeout.

| Elixir / OTP | Native mode | Seed | Seconds | Acceptance SHA-256 |
| --- | --- | ---: | ---: | --- |
| 1.20.2 / 29.0.4 | Normal | 552575 | 1303.7 | `738b224f06e86ba37a4bb659935a6f05a3df094c0b4c41bc2f1e5ba503effa3f` |
| 1.18.4 / 27.3.4.15 | Sanitized | 449393 | 2039.7 | `1fd9183b0efeb17393549087bbb18e8a44cdf02c7ac01ace31bff6046e24a739` |

Each runtime passed 445 tests, with the physical case excluded. The 44
required cases comprised 39 shared-SDK checks and five native contract
checks. There were no missing, duplicate, unexpected or failed cases.
Source identities matched before and after each run. Both lanes
reported zero owned networks and containers after cleanup.
