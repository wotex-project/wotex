# Temporal and recovery evidence for the installed archive

On 2026-12-19, `packages/wotex-routines` at commit
`012e8c7d3d3a5e6b730f64ac1839426b57c8879b` passed the nine
[temporal software cases](../specs/WRO.03-temporal-host.md). The two
consumers used one set of WoTEx archives in separate builds. The calendar
consumer selected [ExBooking 0.3.1](https://hex.pm/packages/ex_booking/0.3.1)
by its exact archive digest. The host consumer owned a private disk-backed
Mnesia store and had no calendar dependency.

Commit `0041cb331cbf69f0450c52c1e97b81212b13ee58` contains the same
Git tree as the tested revision.

| Elixir and OTP | Package | Calendar | Civil | Host | Interrupted writers | Fresh readers |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 1.18.4 and 27.3.4.18 | 355 | 10 | 11 | 15 | 10 | 2 |
| 1.20.2 and 29.0.4 | 355 | 10 | 11 | 15 | 10 | 2 |

Every listed case passed. The counts exclude the deliberately stopped
writer VMs from the ExUnit totals. The current toolchain's full package
gate measured 95.5% line coverage. Both runs compared all 29 core,
83 Continuum and 108 Routines archive members with source. Each calendar
consumer checked 165 module paths before and after the cases, including all
28 producer and 16 Tz 0.28.4 modules. Those five applications stayed stopped.

## Reproduction

Run from the repository root with each selected toolchain and separate
build directories. Set `OCCURRENCE_ARCHIVE` to the absolute path of the
inspected Hex tarball. The matching pin below is for that archive only.

```sh
mix pkg wotex-routines run --no-start bin/check_archive.exs \
  --occurrence-archive "$OCCURRENCE_ARCHIVE" \
  --occurrence-sha256 f65b4a67305db0d333276d9fa6411bddcdedeea2294c262c20be1cfaa18ffca7 \
  --civil-consumer --host-consumer
```

The runner checked the 41-member producer archive before extraction. It
derived the producer basis from those same bytes. The unpinned development
path also passed the ten calendar cases in a separate run. Missing,
duplicated, relative and mismatched pinned inputs failed before the build.
A separate count check expecting twelve civil cases failed after all eleven
actual cases passed. No public release selection changed. The package still
declares optional ExBooking 0.2.3 and tests unavailability under that pin.

## Case map

Test files below are relative to `test/wotex/routines/` for package cases and
`test/support/archive/` for extracted consumers.

| Case | Executed check and observation |
| --- | --- |
| WRO03-T1 | `calendar_consumer.exs` preserved original UTC and nominal times across paging, clipping boundaries, global COUNT, Stockholm and New York folds and gaps, changed time-zone context and Time@2. |
| WRO03-T2 | `temporal_test.exs`, `driver_test.exs` and `host_consumer.exs` checked clock corrections, saturation, interrupted publication, repeated wakeups, missed-window compaction and boot changes. No late burst or duplicate original was admitted. |
| WRO03-T3 | The host changed 26 guards at reserve, claim and handoff, raced claimants and retained uncertain handoffs. A restored grant value could not revive the stale decision. |
| WRO03-T4 | The host exercised twelve rollback positions across four stages. The recovery consumer interrupted ten separate non-distributed VMs. Two later VMs checked the ledger before and after reconciliation. |
| WRO03-T5 | `civil_test.exs` and `civil_adapter_test.exs` checked closed patterns, native values, limits and the unavailable producer path. |
| WRO03-T6 | `civil_consumer.exs` checked literal gap and fold projections, UTC filtering and wide signed offsets with the real producer. The ten retained calendar cases also passed. |
| WRO03-T7 | Independent Gregorian weekday calculations, partitions, clock changes, provider contexts and regenerated members preserved original identity or refused stale input. |
| WRO03-T8 | The civil consumer and adapter tests exercised 366 dates, 732 points, exact callback counts, complete-output limits, malformed replies, late refusal and private-data redaction. |
| WRO03-T9 | The complete-ambiguity cases exercised threefold and 732-way folds, a filtered third position, policy selection, forged positions and the 732/733 work boundary. No partial result was admitted. |

## Recovery observations

Four writers stopped after all row writes inside an uncommitted transaction.
Six stopped after synchronizing a recorded step. Each child exited at the
specified interruption marker. The first restart checked the exact owner,
work, charge and receipt rows. It reconciled handoff history and changed the
boot identity. The next restart checked the persisted result and retried each
transition. No replay or refund occurred.

| Interruption | Final history | Independent local send observed |
| --- | --- | --- |
| Before reserve committed | Blocked | No |
| Waiting, after reserve, after claim, before claim or before handoff committed | Cancelled | No |
| After the handoff marker | Unknown | No |
| After the simulated send or before settlement committed | Unknown | Yes |
| After settlement | Settled | Yes |

The two readers each checked all ten cases, with one blocked, five cancelled,
three unknown and one settled. The producer's presence did not affect the
host's dependency set. Both runs removed their disposable consumer trees.

The profile covers one owner, one ordinary work slot and separate higher-risk
capacity. Clock inputs, local sends and matching reports are synthetic.
These runs exercise real process loss and transaction recovery. They do
not establish power-loss durability, replication, a trusted installed
clock, physical response or authority to actuate a device. The
[earlier host cohort](host-transactions-2026-12.md) remains scoped to its
recorded source.

## Digests

Both toolchains produced the same values. File paths are relative to the
Routines package.

| Archive or lock | SHA-256 |
| --- | --- |
| `wotex_routines` archive | `e551d198358149ea5fe58dfb1dc6e50cd880bdd646b07887ea83e4e407d7a4d7` |
| `wotex` archive | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| `wotex_continuum` archive | `775bc6a6a965f3bae80016a9da216f9ac3b593e3e9a58c08fec246a1d692e721` |
| `ex_booking` archive | `f65b4a67305db0d333276d9fa6411bddcdedeea2294c262c20be1cfaa18ffca7` |
| Calendar consumer lock | `f44917bcc0549d81dd5b68dc44dcbd075d21a663940cb5b2a3c65eda18ba5c92` |
| Host consumer lock | `3445d0c0f7bf6dc2d8a760b7ccbe1c33ecbff1da501325ec212e91f620362ebb` |

| Source or fixture | SHA-256 |
| --- | --- |
| `bin/check_archive.exs` | `ae55ed1f829d16266de147aab6faceee32931ff868127b5598647ead21c1ebb2` |
| `bin/occurrence_archive.exs` | `c6161625e6b77b6d997abc6f23375f0078a0c5771ad1e6116a525b592cc43fac` |
| `mix.lock` | `f1b4cbefa208d63a808bf822215a04a237895bf87c792b690fee1a398c31ae8e` |
| `priv/vectors/wro-01.json` | `ccdb1037baf90790a9f691aa9216a92abd41ad27c6561faedc65042ae3c7881f` |
| `priv/vectors/wro-03-civil.json` | `702ee1fc0d3d57fff1875c5d3a458b26b07941b224877b6310a036910b278f25` |
| `test/support/archive/occurrence_run.exs` | `b57b4559c5dd12927e41e65f3dbafad3cf0cac4bb82447d020bc24085c156d63` |
| `test/support/archive/calendar_consumer.exs` | `563ac6dc84819821f5f70790e53de87ab4b040e4f1325d1c73c21f0bb33d11eb` |
| `test/support/archive/civil_consumer.exs` | `1b18701d9f9277ca942d9af9b80627793038e7da591fd3eb1372ef4a84348a15` |
| `test/support/civil_fixtures.exs` | `58ee1dc575588ed336a41d605615a62ed23d80e5640b9ad28c38685273f4f886` |
| `test/support/archive/decision_inputs.exs` | `290d1492e7ab82e599badbe44d764e629f2bf021fa1b2ee68b0c4fe2a3629109` |
| `test/support/archive/decision_identity_consumer.exs` | `b54caf87379412ddaa2c4e02c93ef6f627bdfed5315985318f839d5147305248` |
| `test/support/archive/host_store.exs` | `c35b39d5163193083e62b33fafdd60b2fce52eeb56dd925e1525312786feee13` |
| `test/support/archive/host_inputs.exs` | `0b94fc05bc0d34afdf37b95043596b041396f80917d4ece87e04ce3dcd879577` |
| `test/support/archive/host_transaction.exs` | `bc5603521482ea84956f9208e9bbe7804b41acfc80086a6a4e44bd903ac0df5e` |
| `test/support/archive/host_consumer.exs` | `67272b4a650ef70c3d75169121ff210d1548303c35ea286e01e6e1abda119cd4` |
| `test/support/archive/host_run.exs` | `d0de1c8e3d4f4fc8d683b7dfa1cb59161312b58906e80002ed77526cf62c6f73` |
| `test/support/archive/host_recovery.exs` | `58ef5a58d9ff1d93edc0b3b401423a9bed95915579699d854fe7231512eefa67` |
| `test/support/archive/host_recovery_run.exs` | `13cb342797d35637eacb55f296adeedb1d1347235bdc97625fac3c423ab6a42c` |
