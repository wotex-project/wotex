# CoreBluetooth software qualification, December 2026

The source was `938b498ecf6f94ae1c3384c31a74f9a5a2f2d857`, directory
`packages/wotex-ble`, tree `c67c644d03994e34b453bbafd7ec24e0c01e8d1e`. The two
macOS 27.2.1 arm64 runs used SDK 27.2. These are local builds and archive
consumers. No published artifact or physical peripheral was exercised.

| Elixir | OTP | Focused tests | Installed baselines | Expected mutation refusals |
| --- | --- | ---: | ---: | ---: |
| 1.20.2 | 29.0.4 | 71 | 30 | 10 |
| 1.18.4 | 27.3.4.18 | 71 | 30 | 10 |

## Checks

Run from the repository root with a different empty absolute workspace for
each build. The device file contributes one excluded hardware case on each
lane. The additional probe repetition ran on the current lane only.

```sh
mix pkg wotex-ble wotex.ble.corebluetooth.build --workspace "$workspace"
mix pkg wotex-ble test test/wotex/ble/corebluetooth_client_test.exs \
  test/wotex/ble/corebluetooth_stream_test.exs test/interop/corebluetooth_device_test.exs \
  --warnings-as-errors --seed 41
MIX_ENV=test mix pkg wotex-ble run --no-start bin/check_archive.exs --corebluetooth-consumers
MIX_ENV=test mix pkg wotex-ble run --no-start bin/check_archive.exs --write-mode-consumers
```

The seven probe tests also passed four consecutive runs with
`--only probe --repeat-until-failure 3`. An injected peer behind the guardian
exercised plan and pin admission, command queue evidence, loss of a result or
close fence, expiry before submission, notification retirement, owner and
adapter loss, and replacement with a new baseline. A false denial, wrong loss
cause and unexpected acceptance were each rejected.

The CoreBluetooth Client and Runtime consumers each passed one identity,
one build and seven behavior cases. The write-mode wire and Runtime consumers
each passed one identity and five behavior cases. Every mutation failed by
assertion. There were no harness errors, skips or exclusions in the installed
consumer cases.

| Mutated consumer | Mutation | Failed assertions per lane |
| --- | --- | ---: |
| `core-client` | `command_substitution.ex` | 3 |
| `core-client` | `fabricated_queue_evidence.ex` | 1 |
| `core-client` | `premature_credit.ex` | 2 |
| `core-runtime` | `lost_accepted_status.ex` | 1 |
| `core-runtime` | `ignored_target.ex` | 1 |
| `core-runtime` | `foreign_backend.ex` | 1 |
| `write-wire` | `command_substitution.ex` | 4 |
| `write-wire` | `fabricated_acceptance.ex` | 1 |
| `write-runtime` | `lost_accepted_status.ex` | 2 |
| `write-runtime` | `ignored_read_selector.ex` | 1 |

## Inputs and outputs

Each manifest was checked against its 16 native inputs, seven build sources
and 12 artifact files. The two builds produced identical Host and guardian
executables. Both consumers of each kind used the same lock. All values in
the following table are SHA-256 digests.

| Item | SHA-256 |
| --- | --- |
| Source revision | `3e2a3a91971ffe66407c6191de1fc851e1bf55acc96bec53695179f3c286f105` |
| Manifest, current | `aeb347a60a9f2f95a50efa15e6178fb72f7a8c039e5ae612bf0bf184149c4ec7` |
| Manifest, minimum | `39d29cf37ebd2496bd0ea5fb8199bc4e2d8e4f59605e218878205aa0aa050191` |
| Host | `40a515c65aff1a60ef01d35d6d19a4604fb7d7dd285ec54ddfaed8bf213ed9fd` |
| Guardian | `553ead5a7a3ad5efda37123faba73cd2c02aa565230ddde8a610f24e5bc31c0d` |
| wotex archive | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| wotex_runtime archive | `bbfb52c32add7b1be7e55e205e05f14a5be85cd68cd3e6f72ad95ea49de85443` |
| wotex_ble archive | `ad2208f708d6b3c99ec90c6a19210c2b3f797ebaf9c165a786fc591d76a17d5f` |
| CoreBluetooth runner | `67e7eadf271f8d9c54f25c369c5bb1672225c8241740ed6c64bc2de3fd4222a3` |
| client lock | `aaaf7542e62e3f279cfbc5b18e56affdee67007a3d9f3d95afdc8001196352df` |
| client independent peer | `9451284029fcb9458d71ef74461bc4332bf12479cfa2a1de7b92ec856e78177e` |
| write-mode runner | `bd3730fbd1f818590613bd4c69fd5b849c0a950b6950c8d77d4886e7b53ea77a` |
| wire consumer lock | `ed41f04d85c5ab5aeaf124bb2223d5880b0b95650a745cb6f6b7b94ad40f0845` |

The Host reported the expected ready event. The build checked the embedded
usage description and included the IOKit power observer. The manifest records
no advisory scan and leaves bootstrap descendant cleanup unverified. Readiness
here is the software handshake. Actual permission decisions, manager state,
power transitions, peripheral readiness, controller behavior and radio effects
remain outside this evidence. WBL.08 stays partial.
