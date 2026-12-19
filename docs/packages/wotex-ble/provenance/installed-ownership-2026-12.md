# BLE ownership and deadlines in installed archives

On 2026-12-19, both isolated consumers ran against repository commit
`f276fa24e2324e383ac7b5990f21494f8714c9cd` on macOS arm64.
The subject was `packages/wotex-ble` with `packages/wotex` and
`packages/wotex-runtime` from the same commit. The tests exercise
[WBL.01 § C03](../specs/WBL.01-library-contract.md#wbl-c03--session-ownership-and-deadlines),
[WBL.07](../specs/WBL.07-native-backend.md) and
[WBL.08](../specs/WBL.08-write-modes-and-native-hosts.md).

## Installed inputs

Each run exported the three package directories from Git into a fresh
temporary directory. It ran `mix hex.build --output` there with
`MIX_ENV=prod` and sibling selection unset. Every extracted member had
to match its Git blob and file mode. Duplicate members failed the check.

| Package | Files | BEAM modules | Archive SHA-256 |
| --- | ---: | ---: | --- |
| `wotex` | 29 | 18 | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| `wotex_runtime` | 51 | 49 | `9dcd516de1721a01fc66dd6cbb6715385deb72753353b53953282fc0c9e3f1db` |
| `wotex_ble` | 103 | 63 | `307e79b5984d4f300a04565b98a78f20d289338e7b0e21e2ec478adc760be230` |

Each Mix consumer used the three extracted directories as explicit
`env: :prod` path dependencies. With `HEX_OFFLINE=1`, it resolved only
Decimal 3.2.1, ExJsonSchema 0.11.5, Jason 1.4.5 and Telemetry 1.4.3
from the BLE lock. Both consumer locks had SHA-256
`3b45f10a170f4ac35056feeaaa28bf71880d5cb0f11840dd9be8c472e32a8d8d`.
The consumers cleared inherited build, dependency and Erlang library
paths. They ran `mix deps.get` and `mix compile --warnings-as-errors`
under `MIX_ENV=test`, then checked each application module's BEAM path
against its own build directory before starting the tests.

## Exercise and results

The consumer copied the four named test files and their test-only peers
from the same commit. Its helper loaded `runtime_error_port`,
`native_fixture`, `startup_barrier` and `dispatch_barrier` from the BLE
test support directory. The Client test loaded `native_command`.
The native fixtures were `scripted_host.cpp`, `corebluetooth_host_peer.cpp`,
`corebluetooth_client_peer.cpp` and `beam_startup_sdk.c`. The consumer's
`priv` link resolved to the extracted BLE archive. It supplied the guardian,
command helper and headers. No checkout library directories were on the
consumer's build path.

```sh
mix test --warnings-as-errors --seed 0 \
  test/wotex/ble/dbus_bridge_test.exs \
  test/wotex/ble/corebluetooth_client_test.exs \
  test/wotex/ble/native_startup_test.exs \
  test/wotex/ble/write_mode_test.exs
```

| Elixir | Erlang/OTP | Passed | Failed |
| --- | --- | ---: | ---: |
| 1.18.4 | 27.3.4.18 | 119 | 0 |
| 1.20.2 | 29.0.4 | 119 | 0 |

The checks held startup receipts across caller and owner exits, blocked
dispatch with work queued, and suspended the BlueZ connection before and
after a write reached the peer. Resuming the connection could neither
send abandoned work nor replay a submitted write. A missing write reply
after submission left the effect unknown. Both workspaces were removed
after execution.

This is evidence for the packaged BEAM code and scripted native
interfaces. It does not establish a public installation, a live BlueZ
daemon, CoreBluetooth permissions, controller behavior or a radio effect.
The [Mac qualification requirements](../specs/WBL.08-corebluetooth-host-v1.md)
remain separate.
