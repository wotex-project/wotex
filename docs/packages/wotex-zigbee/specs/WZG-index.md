# WZG specification index

The development package implements a bounded TI ZNP host slice and a finite
ZCL global attribute codec. Consumer profiles retain device-family semantics.

- [WZG.01 — Coordinator host](WZG.01-library-contract.md).
- [WZG.02 — Network continuity and ZCL](WZG.02-network-zcl.md).
- [WZG.03 — Hardware evidence](WZG.03-hardware-evidence.md).
- [WZG.04 — Qualification runner](WZG.04-qualification-runner.md).
- [WZG.05 — Private device evidence](WZG.05-device-evidence.md).

The [catalogue](catalogue.yaml) records current versions and implementation status.
The TI host API is pinned, but a distributor must configure exact NCP firmware
bytes and qualify a real coordinator and devices before claiming an installed
system. See the [completion plan](../plans/wotex-zigbee-completion.md).
