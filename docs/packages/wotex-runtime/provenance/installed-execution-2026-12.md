# Installed Runtime execution on macOS and Linux

On 2026-12-19, six isolated consumers each passed all 19 cases with
no exclusions, skips or failures. Each installed the two unpacked libraries
in a fresh Mix build and kept both library applications stopped. The
consumer supplied registration, policy, trust, time and supervision.

The source commit is `214c4407149727d628f605182fa4afb3c93d11e5`.

Commit `051f5ff02bec3b5c36cd224a62b64110281f24c6` contains the same
Git tree as the tested revision.

| Package path | Git tree |
| --- | --- |
| `packages/wotex-runtime` | `5e2c85d90aa34ff0ac05e25b19a630c2768bfea1` |
| `packages/wotex` | `87820b5d1a3e1632efb78c76cbe980d902654c40` |

## Executed behavior

| Owner | Cases | Independent observations |
| --- | ---: | --- |
| [Admission 1.1.4](../specs/WRT.04-implementation-admission.md) | 6 | Zero, one and two registrations, a pin over the installed BEAM files and a separately verified update. The supervisor trace showed no task for a stale admission and one task for its replacement. |
| [Lifecycle 1.1.3](../specs/WRT.05-implementation-lifecycle.md) | 9 | Three generation and owner tests, two stateful store tests and four observation tests. They checked routed responses, worker exits, the file after owner loss and actual handler removal on a shared event manager. |
| [Codec 1.4.4](../specs/WRT.06-bounded-codec.md) | 2 | Two instances consumed 57 distinct JSON vectors. The consumer compared literal output bytes and refusal codes, observed task retirement and exercised the 65,536-byte request boundary. |
| Package dispatch and framing | 2 | ExposedThing dispatch and typed refusal, followed independently by incremental codec wire checks. |

The consumer generated two temporary Ed25519 key pairs for a fixed test
root. It checked both signatures against the public keys and matched the
scope, target, descriptor, installed BEAM inventory, metadata versions and
expiry. A new process wrote the accepted version and receipt digest to a
local file and exited. A separate reader compared the exact receipt with
that record. Missing time or root state, incomplete signatures, revoked
signers, expired metadata, replay, identity changes, policy denial and a
failed write returned no approval. The previous record survived refusal.
Neither verifier nor signing material ships in the Runtime archive.

The store exercised exclusive ownership and an interrupted write. The
file retained one append and the consumer held the resource for recovery.
Two observers borrowed an independently started OTP event manager. The
consumer verified separate credit, drain, revocation, owner loss during
opening, loss with a pending value and rejection of retired generations.

## Archive replay

Both builders used Hex 2.5.1 and `MIX_ENV=prod mix hex.build` with sibling
paths disabled. The Linux builder used committed package trees in a
network-disabled ARM64 guest. For each pair, the checker verified the
supplied SHA-256 digests and the inner Hex checksums. A separate comparison
matched every regular member to its source at the recorded commit.

| Builder | Runtime archive SHA-256 | Core archive SHA-256 |
| --- | --- | --- |
| macOS | `38bdd8090487b7d4cf0fb6570f1f7d0ea0f43ff508c1998747aaa3b557f82947` | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| Linux | `46d2dc738924c17ebb5f5ed98f859e066f12e83f66ac5f8dc94d9d8de95cf56e` | `6144d541b9545180ac57e3fd32dc0c67574ebf95a9fc3684a0c4d859ccba46f3` |

Both builders produced identical extracted file names and bytes. For each
inventory, sort relative paths in byte order. Concatenate each UTF-8 path,
one zero byte and the 32-byte SHA-256 of that file. Hash the concatenation
with SHA-256.

| Inventory | Files | Digest |
| --- | ---: | --- |
| Runtime | 51 | `c7b4d40abbc9d077949ee5c49b0e2a5081389a1b4904b8ba5cddb0a4ec6c1e8d` |
| Core | 29 | `9e94ed60a6449b6444df4f7499b44f40b3103a68ab4c5e6a44b5b104db617d91` |

Each host ran the following command from `packages/wotex-runtime` once
per pair. The four shell variables identify the absolute archive paths and
digests from the same row. The dependency cache held only the selected Hex
packages. The consumer resolved and rechecked its lock in separate Mix
invocations and compiled with warnings as errors.

```sh
env -u WOTEX_PATH_DEPS -u WOTEX_CORE_ARCHIVE HEX_OFFLINE=1 \
  elixir bin/check_package.exs \
  --archive "$RUNTIME" --sha256 "$RUNTIME_SHA256" \
  --core-archive "$CORE" --core-sha256 "$CORE_SHA256"
```

| Reader | Elixir | Erlang/OTP | macOS pair | Linux pair |
| --- | --- | --- | ---: | ---: |
| macOS 27.2.1 ARM64 | 1.18.4 | 27.3.4.18 | 19 | 19 |
| macOS 27.2.1 ARM64 | 1.20.2 | 29.0.4 | 19 | 19 |
| Linux 7.2.12 ARM64 guest | 1.20.5 | 28.5.0.10 | 19 | 19 |

All six consumer locks had SHA-256
`ed41f04d85c5ab5aeaf124bb2223d5880b0b95650a745cb6f6b7b94ad40f0845`. The following inputs are relative to
`packages/wotex-runtime` except for the Core lock and the four dependency
archives.

| Input | SHA-256 |
| --- | --- |
| `mix.lock` | `f0d057b664755329c58f06df3df46c4c178b314c40e1d3fba677ec1d17de6219` |
| `bin/check_package.exs` | `96d92ab4218834e8ef99b6c302b2d9fb816adc256ee4dde132e69dbbef2089b0` |
| `bin/package_archive.exs` | `88ff9ce0a7905e10bb2b4f3959c29a20a305ea0e3e71853664d28afc0b7938a5` |
| `bin/check_boundary.exs` | `84570ad382247631486e7b179aeb2301ee115611558e636520e8d8f3fe0b1bec` |
| `test/support/installed_runtime.exs` | `55864b750b9e3ac5c86a96ab838cce5644b166824833ab13216894632f58e813` |
| `test/support/installed_verifier.exs` | `243cb02fefccd04171f7615103b1aa968bb517f64592a44c9b409a3e02a9984d` |
| `test/support/installed_updates.exs` | `99656e13e29e18819019ea9730c5a65202c519a63a3b9486c8e9bd043785ca98` |
| `test/support/installed_admission.exs` | `104aa81030d2b53622aa76cd10ce72f2647a2c58c32acba3694b10772fda1b8b` |
| `test/support/codec_json_vectors.json` | `2ad13a796e4ac0c79f8e4fb82415722b288c22b3eec46810a221eace03933aec` |
| `test/support/installed_codec.exs` | `bec50aeeaf01e3278fc15a1031e7aab773acb3b1c9202c3c88b80d49042a1157` |
| `test/support/installed_lifecycle.exs` | `19265ecf703d7e7080ed2fb93a13d6729901b147cdb10e3f87353e3d0824260e` |
| `test/support/installed_notifications.exs` | `21d266b50c011a94567560d2f40a73db869de15a04e35b4a1a4e01f583599257` |
| `test/support/installed_notification_cases.exs` | `5152782bb6452bd397155ea385bb0672e102b912ab73e8e5182e7c97aa2ffcaf` |
| `test/support/installed_store.exs` | `ef975b24ff94342c40b4a749744bb665c2394fa4f7560b55a41c81057beea7c6` |
| `test/support/installed_store_cases.exs` | `b706391b142ec726e5d363d706f0ec9b3cbc459982c95b3760657b3dba113cb5` |
| `packages/wotex/mix.lock` | `5e88b1d36341f981429619df7b9af3312e0d94a2b718f05be08097a920491530` |
| `decimal-3.2.1.tar` | `d965b1477e3265351fa10f545c318b057254873bee9b86b26e9ed5c474483c75` |
| `ex_json_schema-0.11.5.tar` | `61ed2a8f07bd115e7ab6d45c147642a8c73b962bc419fadbb248046b9d3d0f20` |
| `jason-1.4.5.tar` | `b0c823996102bcd0239b3c2444eb00409b72f6a140c1950bc8b457d836b30684` |
| `telemetry-1.4.3.tar` | `17a63581cf2e832a238287f5fe6811e8ca1f333249f1376ad653164a3c4770d4` |

## Scope

The current macOS repository gate ran `mix check --base HEAD` against
`3d3742f9` before the commit, with 166 Runtime cases at 95.8% coverage
and all 12 dependent fast checks passing. That comparison base has the
same Git tree as `1c8d30efea949267ac826b070d8f320215c68771` in
the current history. The minimum macOS lane passed the same 166 Runtime
cases. The Linux guest ran the isolated consumers.
These are local archive and trusted BEAM results. The fixed-root fixture
has one writer, supplied time and disposable storage. Production trust,
root rotation, power-loss recovery, native enforcement, independent device
adoption, registry installation and release qualification remain separate.
