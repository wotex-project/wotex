# Installed single-owner transaction and recovery checks

On 2026-12-19, the [single-owner profile](../specs/WRO.03-temporal-host.md#installed-single-owner-transaction-profile)
ran against `packages/wotex-routines` at commit
`4859bf08ea3f50842342b59f1f89b65233feb469`. The command below ran from the repository root.
The minimum toolchain used its own test build directory.

Commit `44180ee52d4eb7b96a1c9fae667b6c4410245ff3` contains the same
Git tree as the tested revision.

```sh
mix pkg wotex-routines run --no-start bin/check_archive.exs --host-consumer
```

| Elixir | Erlang/OTP | Passed | Failures | Skips or exclusions |
| --- | --- | ---: | ---: | ---: |
| 1.18.4 | 27.3.4.18 | 15 | 0 | 0 |
| 1.20.2 | 29.0.4 | 15 | 0 | 0 |

Each run compared every extracted member with its source. Core shipped 29
files, Continuum 83 and Routines 107. A separate VM checked the extracted
module paths and passive application state before opening the consumer's own
single-node Mnesia store. The suite required exactly one identity case and
14 host cases. It closed the store before the runner removed the workspace.

## Observations

- Each of 26 guard changes prevented a stale commit at reserve, claim and
  handoff. Two competing calculations could commit only one state change.
  Restoring revoked grant bytes left the previous calculation stale.
- Twelve transaction aborts covered three write positions at four stages.
  Reopening the disk store recovered the committed original, charge, work
  and receipts. A matching report was supplied independently of the send.
- A supervised worker died after reservation, claim, handoff commitment or
  the simulated send. Both handoff losses retained unknown history. Neither
  allowed replay or a refund. Cancellation before handoff preserved spend.
- A two-millisecond delay retained an issued, inert start at elapsed 20 when
  publication occurred at 24. A new complete decision was necessary for the
  effect. A substituted start, altered grant history or boot change refused.
- A full driver queue discarded pending work after the current cut became
  stale. Clock rollback did not repeat an original. With 200 ms periods and
  100 ms half-open windows, the missed range compacted one million expired
  intervals and left ordinal 1,000,001 eligible for separate calculation.

The consumer uses one definition, one root, one ordinary work slot and one
separate higher-risk slot. Clock inputs, changes, local send messages and
receipts are synthetic. Store transactions, driver processes and process loss
are real. This run covers software recovery under those conditions. It makes
no claim about power loss, cross-host replication, production clock quality,
device behavior or physical effects.

## Reproduction inputs

The archives and consumer lock were identical across the two runs. Paths in
the table are relative to the Routines package. The package lock belongs to
the repository build. The generated consumer lock belongs to the isolated VM.

| Input | SHA-256 |
| --- | --- |
| `wotex` archive | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| `wotex_continuum` archive | `775bc6a6a965f3bae80016a9da216f9ac3b593e3e9a58c08fec246a1d692e721` |
| `wotex_routines` archive | `5bb8037bd9f9e6561f2b1e8b141512b82921d28c8e265bb3e1691e9d8b28c4e6` |
| Consumer lock | `3445d0c0f7bf6dc2d8a760b7ccbe1c33ecbff1da501325ec212e91f620362ebb` |
| `mix.lock` | `f1b4cbefa208d63a808bf822215a04a237895bf87c792b690fee1a398c31ae8e` |
| `bin/check_archive.exs` | `dad2e30ef4dddb191f54fdfb1512b86897d50919e5ce7abf7c3be24bca0e54dc` |
| `priv/vectors/wro-01.json` | `ccdb1037baf90790a9f691aa9216a92abd41ad27c6561faedc65042ae3c7881f` |
| `test/support/archive/decision_identity_consumer.exs` | `b54caf87379412ddaa2c4e02c93ef6f627bdfed5315985318f839d5147305248` |
| `test/support/archive/decision_inputs.exs` | `290d1492e7ab82e599badbe44d764e629f2bf021fa1b2ee68b0c4fe2a3629109` |
| `test/support/archive/host_consumer.exs` | `67272b4a650ef70c3d75169121ff210d1548303c35ea286e01e6e1abda119cd4` |
| `test/support/archive/host_inputs.exs` | `0b94fc05bc0d34afdf37b95043596b041396f80917d4ece87e04ce3dcd879577` |
| `test/support/archive/host_run.exs` | `d0de1c8e3d4f4fc8d683b7dfa1cb59161312b58906e80002ed77526cf62c6f73` |
| `test/support/archive/host_store.exs` | `84a978cea326ab5f09bc378bf9875396f1aac4e2adfb0df3ff355404d7b999af` |
| `test/support/archive/host_transaction.exs` | `bc5603521482ea84956f9208e9bbe7804b41acfc80086a6a4e44bd903ac0df5e` |
