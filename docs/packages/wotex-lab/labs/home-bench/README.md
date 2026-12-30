---
id: lab-home-bench
---

# Home bench cohort

This lab uses one set of available devices. Select another device with
the required capabilities when it suits the test. Record its own baseline,
firmware and results. The [physical lab catalogue](../README.md) covers
other combinations.

## Goals

Use existing hardware for the first physical checks.

1. Pi 3 Model B v1.2 as Linux/BlueZ host.
2. Nano 33 IoT #1 as BLE/GATT Thing.
3. Nano 33 IoT #2 as HTTP/MQTT Thing.
4. ADA189 PIR and Nano IMU as physical inputs.
5. Uno R3 as deterministic USB serial fixture.
6. ESP-01S as optional independent Wi-Fi implementation.
7. Shelly Motion 2 as independently manufactured LAN device after local API qualification.
8. Run the universal WoT comparison across BLE and HTTP/MQTT.

For the [reference Nerves check](../../plans/qualification.md#optional-nerves-hardware-qualification),
use a Pi 5 and dedicated media. A separate `rpi3` image can exercise
the existing Pi 3. Boot the Linux and Nerves hosts separately.

## Non-goals

- carrying a boot result from one target to another
- claiming all protocol packages physically qualified
- LoRaWAN
- cloud-only integrations
- any unidentified board.

See the [inventory](../inventory/README.md) and
[universal WoT comparison](../universal-wot.md).
