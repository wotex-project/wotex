# Wotex Runtime package guidance

Wotex Runtime (`packages/wotex-runtime`, Hex `wotex_runtime`) owns
consumer-neutral interaction mechanics on top of the `wotex` values:
ConsumedThing and ExposedThing plans, deterministic Form and binding-profile
selection, the credential and transport ports, retry classification and
caller-supervised subscriptions. Wotex core owns the W3C Web of Things values
and terminology; this package inherits those types. Repository-wide rules are
in the root `AGENTS.md`.

## Invariants

- Unsupported operation, direction, security and binding cells fail explicitly.
  Synchronous planning and requests execute in the caller. Subscription names,
  ids, port configuration, receivers and restart policies are explicit.
- No database, Repo, migration, Ash, Phoenix, Ecto, Oban, endpoint, global
  registry, application callback, entitlement, or provider implementation.
- Loading starts no process. Short operations stay in the caller. A subscription
  starts only through an explicit caller-configured child specification.
- The caller supplies request identity, deadlines, credentials, transports,
  names, supervision, and policy decisions.
- A protocol result is not canonical Property truth or proof of an Action
  effect.
- No mutable source selection. The normal `wotex` dependency is a released
  core version; `WOTEX_PATH_DEPS=1` selects `packages/wotex` for development
  only.
- Package and archive checks must prove that `docs/` and the local tracker in
  `docs/tasks/local/wotex-runtime/` stay out of the archive.

## Where things are

- `lib/wotex/runtime.ex`: the TD 1.1 operation vocabulary (`operations/0`,
  `thing_operations/0`).
- `lib/wotex/runtime/consumed_thing.ex`: ConsumedThing construction, short
  operations and subscription child specifications (WRT.01, WRT.03).
- `lib/wotex/runtime/exposed_thing.ex`: handler dispatch by exact operation and
  affordance name (WRT.02).
- `lib/wotex/runtime/form_selector.ex`, `selection.ex`, `binding_profile.ex`:
  deterministic Form and binding-profile selection.
- `lib/wotex/runtime/transport.ex`, `credentials.ex`: the consumer ports;
  `port_call.ex` isolates raised callbacks; `execution_context.ex` carries
  credentials across one port call only.
- `lib/wotex/runtime/subscription.ex`, `subscription_opening.ex`: the
  caller-supervised observation and Event subscription process and its
  interruptible establishment.
- `lib/wotex/runtime/{context,request,result,error,limits}.ex`: request and
  result values, the stable error and fixed admission limits;
  `retry.ex`: pure retry classification; `telemetry.ex`: event names.
- `lib/wotex/runtime/codec/beam.ex` and `codec/beam/execution.ex`: explicit
  trusted decoder execution under a separate local consumer-owned Task.Supervisor.
  One VM timer covers startup through output admission. A custodian owns startup
  and task retirement; pending supervisor starts retain unconfirmed cleanup.
  The codec Beam tests cover stalled startup, late policy/clock changes, owner
  loss, lower cleanup ceilings and output admission. Native custody stays with
  protocol bindings; this is no generic native process manager.
- `bin/check_package.exs`: archive and minimal-consumer check;
  `bin/check_reference_consumer.exs`: the WRT-C04 reference consumer;
  `bin/check_boundary.exs`: the consumer-neutral source scan.
- Find WRT.01 through WRT.06 and the status catalogue in
  `docs/packages/wotex-runtime/specs/`. The completion contract in
  `docs/packages/wotex-runtime/plans/wotex-runtime-completion.md` covers
  WRT-C01 through WRT-C09. The same directory has separate plans for
  WRT-C02 through WRT-C06.
- Test support in `test/support/`: `TDFactory` builds Thing Descriptions,
  `FakeTransport` and `FakeCredentials` implement the ports, `OpeningPort`
  drives subscription establishment. The `installed_*.exs` files exercise
  the archived library in an isolated consumer.

## Working on this package

| Tier | Command |
| --- | --- |
| 0 | `mix pkg wotex-runtime test test/wotex/runtime/<file>_test.exs`, or `mix impact Wotex.Runtime.ConsumedThing read_property --run` |
| 1 | `mix check.fast --package wotex-runtime` |
| 2 | `mix check` (full gate here, fast gate in every dependent) |

The full gate alone is `mix pkg wotex-runtime check --no-retry` (equivalently
`WOTEX_PATH_DEPS=1 mix check --no-retry` inside `packages/wotex-runtime`); it
adds dependency audits, Doctor, docs, the coverage floor, Dialyzer, the boundary
scan and the archive check. Run `mix dialyzer.pkg wotex-runtime` in tier 1 when
a typespec, a port callback or an inferred return type changed.

Tests by area, all under `test/wotex/runtime/`:

- ConsumedThing construction, short operations, credential isolation, port
  errors and request telemetry: `consumed_thing_test.exs`.
- ExposedThing dispatch: `exposed_thing_test.exs`.
- Form and binding-profile selection, including top-level Forms:
  `form_selector_test.exs`.
- Subscription lifecycle, receiver death, overload and unsubscription:
  `subscription_test.exs`; establishment, handoff and early frames:
  `subscription_opening_test.exs`.
- Context, BindingProfile, Result and retry values: `value_test.exs`,
  `retry_test.exs`.
- Passive load, the `WOTEX_PATH_DEPS` switch and the operation vocabulary:
  `library_contract_test.exs`.
- Locked Decimal parser boundary: `dependency_security_test.exs`.
- Package contents or `mix.exs` `package`: the full gate (archive check).

Both bindings (`wotex-binding-http`, `wotex-binding-mqtt`), all seven protocol
adapters (`wotex-bacnet`, `wotex-ble`, `wotex-coap`, `wotex-matter`,
`wotex-modbus`, `wotex-opcua`, `wotex-thread`) and `wotex-lab` call this
package's public API; each implements `Wotex.Runtime.Transport` and returns
its request, result and error values. Before changing a public function or a port
callback, list its callers with `mix refs Wotex.Runtime.Module fun` and the
tests to run with `mix impact Wotex.Runtime.Module fun`.

Explicit-only lanes, run from `packages/wotex-runtime` with an exact core
archive: the WRT-C04 reference consumer
(`WOTEX_CORE_ARCHIVE=/absolute/path/wotex-0.1.0.tar elixir bin/check_reference_consumer.exs`)
and the WRT-C05 release-evidence commands listed in
`docs/packages/wotex-runtime/plans/WRT-C05-release-evidence.md`. There is no
native build, software profile or container lane.
