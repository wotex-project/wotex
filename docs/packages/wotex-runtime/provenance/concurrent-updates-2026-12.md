# Concurrent update decisions in an installed Runtime consumer

On 2026-12-19, six isolated consumers exercised
[update admission](../specs/WRT.04-implementation-admission.md#a06--acceptance-obligations)
at commit `ba69cae302c9ce9195228ee47ee7014e7aad4809`. Runtime and Core came from
`packages/wotex-runtime` and `packages/wotex` respectively. The consumer
owned the signing policy, clock, checks and local version file. The
libraries remained stopped.

## Competing writers

Before the change, a writer could check a version, pause and then claim
the staging name after another writer had published a newer version.
In one local run the consumer approved version 27 but stored version 13.
A separate race accepted two different receipts at the same version.

The verifier now checks the committed record again while holding the
exclusive staging file. A successful rename publishes the complete
40-byte record and releases the staging name. A contender that failed to
claim that name cannot remove it.

The six update tests passed across twelve local runs with different
seeds. The installed suite added three cases to the
[earlier nineteen](installed-execution-2026-12.md).

- Sixteen signed candidates competed at each version from 12 to 15.
  Each group had one winner. Every repeat installation failed. Only the
  winning receipt passed a fresh current-version check.
- Sixteen writers competed with versions 12 through 27. The final file
  contained the largest version that actually returned approval. A
  fresh writer subsequently installed version 28.
- A writer exited with an incomplete staging file. Readers still found
  the previous record and a new writer could neither publish nor delete
  the partial file. After observing the exit, the consumer removed that
  specific file and installed the next version.

The cases assume cooperating processes, private local storage, exclusive
creation and same-directory atomic rename. They do not measure recovery
after power loss, storage controlled by another writer, root rotation,
network storage or native process enforcement.

## Installed checks

| Reader | Elixir | Erlang/OTP | macOS archives | Linux archives |
| --- | --- | --- | ---: | ---: |
| macOS arm64 | 1.18.4 | 27.3.4.18 | 22 | 22 |
| macOS arm64 | 1.20.2 | 29.0.4 | 22 | 22 |
| Linux arm64 | 1.20.5 | 28.5.0.10 | 22 | 22 |

All six installations passed without skips or exclusions. Each reader
checked the same eleven consumer inputs against Git and resolved the
same four dependency archives. The isolated lock had SHA-256
`ed41f04d85c5ab5aeaf124bb2223d5880b0b95650a745cb6f6b7b94ad40f0845`.
The Runtime package suite separately passed 165 tests and one doctest
on both macOS lanes. The Linux guest ran the installed consumer.

From the repository root, repeat this command with the absolute paths
and digests for one builder at a time. The Linux guest ran the checker
from its own package copy with the same arguments and an offline cache.

```sh
mix pkg wotex-runtime cmd env -u WOTEX_PATH_DEPS -u WOTEX_CORE_ARCHIVE \
  elixir bin/check_package.exs \
  --archive "$RUNTIME" --sha256 "$RUNTIME_SHA256" \
  --core-archive "$CORE" --core-sha256 "$CORE_SHA256"
```

## Verified inputs

The extracted names, modes and bytes matched the source tree across
both builders for all 51 Runtime files and 29 Core files. The archive
files themselves differed.

| Builder | Runtime archive SHA-256 | Core archive SHA-256 |
| --- | --- | --- |
| macOS | `9dcd516de1721a01fc66dd6cbb6715385deb72753353b53953282fc0c9e3f1db` | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| Linux | `2cca0e4ab1144e77037f45e154d7ea6dcfdc90b66de6019161bd9404572d8de8` | `6144d541b9545180ac57e3fd32dc0c67574ebf95a9fc3684a0c4d859ccba46f3` |

Paths are relative to `packages/wotex-runtime` except for the Core lock
and dependency archives.

| Input | SHA-256 |
| --- | --- |
| `mix.lock` | `f0d057b664755329c58f06df3df46c4c178b314c40e1d3fba677ec1d17de6219` |
| `bin/check_package.exs` | `af5d3c9178c90cb3d0098459c329fb556a68284b6b71150953d1744d99e4c3b5` |
| `bin/package_archive.exs` | `88ff9ce0a7905e10bb2b4f3959c29a20a305ea0e3e71853664d28afc0b7938a5` |
| `packages/wotex/mix.lock` | `5e88b1d36341f981429619df7b9af3312e0d94a2b718f05be08097a920491530` |
| `test/support/installed_runtime.exs` | `55864b750b9e3ac5c86a96ab838cce5644b166824833ab13216894632f58e813` |
| `test/support/installed_verifier.exs` | `23b66c26f057b50395dead8b5029c526f13ec2fff66667a4d657fb83b04aee03` |
| `test/support/installed_updates.exs` | `96970fddcc713cca2c393340d6c2461e0ead21de2a068c5071614c2a14418ca0` |
| `test/support/installed_admission.exs` | `104aa81030d2b53622aa76cd10ce72f2647a2c58c32acba3694b10772fda1b8b` |
| `test/support/codec_json_vectors.json` | `2ad13a796e4ac0c79f8e4fb82415722b288c22b3eec46810a221eace03933aec` |
| `test/support/installed_codec.exs` | `bec50aeeaf01e3278fc15a1031e7aab773acb3b1c9202c3c88b80d49042a1157` |
| `test/support/installed_lifecycle.exs` | `19265ecf703d7e7080ed2fb93a13d6729901b147cdb10e3f87353e3d0824260e` |
| `test/support/installed_notifications.exs` | `21d266b50c011a94567560d2f40a73db869de15a04e35b4a1a4e01f583599257` |
| `test/support/installed_notification_cases.exs` | `5152782bb6452bd397155ea385bb0672e102b912ab73e8e5182e7c97aa2ffcaf` |
| `test/support/installed_store.exs` | `ef975b24ff94342c40b4a749744bb665c2394fa4f7560b55a41c81057beea7c6` |
| `test/support/installed_store_cases.exs` | `b706391b142ec726e5d363d706f0ec9b3cbc459982c95b3760657b3dba113cb5` |
| `decimal-3.2.1.tar` | `d965b1477e3265351fa10f545c318b057254873bee9b86b26e9ed5c474483c75` |
| `ex_json_schema-0.11.5.tar` | `61ed2a8f07bd115e7ab6d45c147642a8c73b962bc419fadbb248046b9d3d0f20` |
| `jason-1.4.5.tar` | `b0c823996102bcd0239b3c2444eb00409b72f6a140c1950bc8b457d836b30684` |
| `telemetry-1.4.3.tar` | `17a63581cf2e832a238287f5fe6811e8ca1f333249f1376ad653164a3c4770d4` |
