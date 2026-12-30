---
id: lab-simulators
---

# Software device simulators

Run device behavior against WoTEx through real local transports. No physical
device or vendor account is required. Elixir owns test setup, inputs,
assertions and teardown. Container peers remain test dependencies and do not
enter the Lab package archive or production application.

| Peer | Owner and purpose |
| --- | --- |
| HTTP/SSE thermostat | Lab's `Reference.Thing` and HTTP fixture exercise Runtime reads and observations. |
| MQTT energy meter | Lab's MQTT fixture publishes device values through the disposable Mosquitto broker. |
| Modbus zone controller | Independent PyModbus 3.16.1 server; Elixir Testcontainers 2.4.0 owns each disposable device. |

## Rehearse a change

Open the Board menu and select **Rehearse a change**. You can also open
`/rehearsal` directly. This page works without Docker, a room or any
connected Things. Each tab owns its trace. Reloading starts over.

1. Select **Separate sensors**. Notice that motion and ambient light
   have different sources. The initial reading is 19,999 millilux.
2. Select **Motion detected**. Open **Go to outcome** on a narrow screen.
   The proposed lamp level is 65%. **Cancel** ends a review immediately.
3. Instead, choose **Lose reply** to record an uncertain attempt. Advance
   **1 ms**, then choose **Report 65%** for the lamp. The new reading
   matches. A report at the same instant would leave the attempt open.
4. Choose **Reset trace**. Try **Limit · 20,000 mlx** before motion, or
   press the manual button first. Neither sequence offers a review.
5. In **Sources**, disconnect the light meter and inspect the other
   readings. Repeat with **Combined sensor**. One disconnection now
   removes both motion and ambient light. **Replace** starts a fresh
   generation with no readings.

Try **Blind position** with an open window, **Media volume** with a
manual change, or **Meter and climate** with falling cumulative energy.
The last example has no Action. These examples use local test values.
No signal or successful reply establishes a physical effect.

Use `Wotex.Lab.Rehearsal.play/2` for other channels, units and sources.
The [rehearsal contract](../specs/WLB.15-capability-rehearsal.md)
defines event order and limits. For example, a test can count a reset
without inferring the energy used between samples.

```elixir
channel = %{source: "meter", domain: {:counter, 0, 1_000_000, "mWh"}, max_age_ms: 60_000}
plan = %{channels: %{"energy" => channel}, rule: nil}
events = [{:sample, "energy", 1, 1, 0, 900}, {:advance, 1}, {:sample, "energy", 1, 2, 1, 0}]
{:ok, result} = Wotex.Lab.Rehearsal.play(plan, events)
1 = result.readings["energy"].resets
```

Run these checks from the repository root. Only the second command
requires Docker. It receives HTTP motion and an authenticated MQTT reading,
checks cancellation, writes a disposable register once and reads it back
over a second Modbus connection. The replay itself owns no transport.

```sh
mix pkg wotex-lab test test/wotex/lab/rehearsal_test.exs test/wotex/lab/rehearsal_limits_test.exs
WOTEX_LAB_SIMULATORS=1 WOTEX_LAB_BROKER=1 mix pkg wotex-lab test test/wotex/lab/rehearsal_simulator_test.exs
mix pkg wotex-lab run bench/rehearsal_bench.exs
```

## Mixed room

The [mixed room](../specs/WLB.13-multi-protocol-room.md) combines all three
peers. In Workbench development or test configuration, set `:mixed_rooms`
to a list of maps. Each entry supplies `:id`, `:title`, `:http_port`,
`:mqtt_port`, `:modbus_port` and `:unit_id`. All peers listen on IPv4
loopback. Set `:mixed_credentials` to a one-argument function that resolves
the room id to `{:ok, {:password, username, password}}` at operation time.
Restrict that broker identity to `lab/<id>/power`. Keep credentials outside
source control. Only development and test builds select the TCP MQTT client.

To keep separate peers on an isolated network, set `:routed_rooms`.
Supply one explicit route per Thing and the same credential resolver.
Each IP must be IPv4 loopback `127.0.0.1` or an RFC 1918 address. Use
an absolute path for each trusted CA and a certificate that identifies
the peer by IP. The paths in this example are placeholders.

```elixir
config :wotex_lab_workbench,
  routed_rooms: [
    %{
      id: "zone", title: "Zone", unit_id: 1,
      thermostat: {:https, {10, 0, 0, 2}, 2443, "/test/http-ca.pem"},
      meter: {:mqtts, {10, 0, 0, 3}, 2443, "/test/mqtt-ca.pem"},
      actuator: {:isolated_tcp, {127, 0, 0, 1}, 5020}
    }
  ]
```

You can also use `{:http, {127, 0, 0, 1}, port}` or
`{:mqtt, {127, 0, 0, 1}, port}` for a local peer. Choose either
independently. Modbus TCP lacks peer authentication and encryption.
Use a private isolated link or terminate an authenticated tunnel at
loopback. All room lists share four slots. Each room needs its own id
and each peer needs a unique IP and port pair. This reference setup
places no limits on how consumer hosts choose their own profiles.

Open the Board menu and start the configured room. Choose **Inspect** on
the thermostat or meter, then **Read** or **Observe**. **Stop** ends the
stream. A gap requires an explicit read. A new meter boot requires a new
room. Run **Smart room** to read all three Things, review the proposal and
either cancel or approve it once. The acknowledgement and subsequent target
read have separate meanings. A lost acknowledgement leaves the effect unknown.
In **Details**, compare the requested target with the later register value.
Missing or conflicting readback ends the attempt without confirmation.
A matching register value tells you nothing about a physical change in room
temperature.

Run the following from the repository root with Docker, Workbench assets
and Chromium available. The tests own the peers and their credentials.
Select the files directly. The browser case has its own `mixed_room` tag
so the existing `--only simulator` CI job does not start the MQTT broker.

```sh
WOTEX_LAB_SIMULATORS=1 WOTEX_LAB_E2E=1 MIX_ENV=test \
  mix pkg wotex-lab cmd --cd hosts/workbench mix test \
  test/wotex_lab_workbench/routed_rooms_test.exs \
  test/wotex_lab_workbench/mixed_rooms_test.exs test/e2e/mixed_rooms_test.exs
```

The broker uses the digest in `test/support/mqtt_broker.ex`. The PyModbus
image uses a pinned Python base, a hash-checked wheel and a tag derived
from all three build inputs. The fault peer records the register requests
and can drop a reply after accepting a write.

## Zone controller

The device has four independent Modbus tables: coils, discrete inputs, holding
registers and input registers. Temperature is initially 21.5 °C, target
temperature 21.0 °C and measured power 420 W. Floating values use two
big-endian registers. The Elixir fixture supplies the complete initial register
image explicitly; the peer uses no wall clock or uncontrolled randomness.

Consumers use the public `Wotex.Modbus` API and
`Wotex.Runtime.ConsumedThing`, with a Thing Description, the package's draft Modbus profile
and an explicit local `nosec` credential port. The eight integration tests cover:

- all four read functions and all four write functions;
- IEEE-754 temperature and power conversion through Runtime;
- Property writes and an explicit setpoint Action through the same consumed Thing;
- setpoint readback without treating an acknowledgement as a changed measurement;
- a real exception response followed by a successful exchange;
- table boundaries and rejected writes that leave existing registers intact;
- reconnect persistence and deterministic reset in a fresh device;
- isolation between two independent devices;
- peer shutdown and connection-owner cleanup.

This is a deterministic device/register peer. Thermal dynamics remain in
`Wotex.Lab.Simulators.Thermal`; its explicit model inputs and synthetic
observations are separate from protocol results.

The [configured Modbus room](../specs/WLB.11-workbench-and-design-system.md#configured-modbus-room-profile)
lets the browser suite select a test controller through a host-owned
profile. The test supervisor starts the peer. Ordinary Workbench startup
does not launch it. The [multi-protocol room](../specs/WLB.13-multi-protocol-room.md)
will combine the three peers in one experiment. The individual suites
do not establish that combined behavior.

From the repository root:

```sh
WOTEX_LAB_SIMULATORS=1 mix pkg wotex-lab test test/wotex/lab/modbus_simulator_test.exs
```

The explicit lane requires Docker. It builds the digest-pinned Python image
with a hash-verified PyModbus wheel, then starts fresh containers on dynamic
ports. Readiness requires the server's listening marker. Testcontainers stops
each peer after its test and provides its resource reaper for interrupted runs.
Normal `mix test` excludes `:simulator` and starts no Docker peer or reaper.
The current Lab CI lane explicitly enables this suite after the source gate.

## Source and dependency choices

The peer uses the upstream
[PyModbus data model](https://pymodbus.readthedocs.io/en/v3.16.1/source/simulator/datamodel.html)
and TCP server, with a small Lab-owned launcher. PyModbus 3.16.1 is BSD-3-Clause;
its wheel identity is fixed in
[`requirements.txt`](https://github.com/wotex-project/wotex/blob/main/packages/wotex-lab/test/containers/modbus-simulator/requirements.txt).
The Python image digest and launcher live beside that file.
[Testcontainers](https://testcontainers.hexdocs.pm/Testcontainers.Container.html)
is an MIT-licensed test dependency. Its test profile selects patched Hackney
4.8.5 rather than the dependency's older HTTP-client requirement. Docker Unix
socket requests use direct connections; the fixture restores the previous pool
configuration after cleanup. No proprietary product simulator source is copied
into these fixtures.

The protocol packages retain their independent software peers: libmodbus for
Modbus, the BACnet stack for BACnet and the Rust peer for OPC UA. Their owning
package gates and software lanes remain authoritative; the Lab does not fork
their transports or convert one passing peer into a blanket protocol claim.
