# WLB.14: External metrics collection and optional dashboard compatibility

Specification version: 0.3.0. Updated: 2026-12-30. Status: implemented.
[WLB.10](WLB.10-metrics-storage-and-ai-inspection.md) supplies the
protected scrape endpoint, direct bridge, dashboard definitions and
server-side import checks. Verify collection without a dashboard first.
Dashboard compatibility has its own explicit selection. See [operator setup](../workbench-operations.md#run-an-external-collector)
and [qualification](../plans/qualification.md#external-collection-without-a-dashboard).
Results cover only the selected host, software and fixtures.

## Scope and ownership

The Workbench exposes the WLB.10 catalogue over an authenticated
Prometheus text 0.0.4 endpoint. Any compatible reader can use it. The
metric names, labels, units and values are independent of the receiver
and presentation software. Keep collection off by default. No Grafana
or ELK installation, service, image, account or credential is required
to run, test in CI or deploy Lab.

The operator owns any collector, storage, dashboard, network and
credentials. The Workbench owns PromEx and its existing protected listener.
The test harness owns only its disposable instances. Host-wide data stays
outside session-room history, tenant queries, experiments and Action
approval. Dashboard download remains inert.

## Inputs and bounds

**WLB14-01.** Add a host option `external_collector`, default `false`,
accepting booleans only. Reject duplicate options. When true require
PromEx, the WLB.10 protected IPv4 loopback scrape listener and no direct
GreptimeBridge writer. Reject remote metrics transport or an additional
writer before starting the listener. Keep the existing deployment defaults
when false. This setting neither launches a collector nor accepts a
destination, password or user query from a browser.

Use the existing separate `GET /metrics` port and Bearer policy. Run
the reference reader in the same private network namespace as that listener.
Provide the token through a private, read-only credentials file, never
a URL, argument, report or label. Use separate credentials for writing.
No viewer identity participates in the collection check.

**WLB14-02.** Use a pinned Prometheus agent as an interoperability fixture
with exactly one static scrape target and one write destination.
Bind all host listeners to loopback. Set a 5-second interval, a 2-second
scrape timeout and a 1 MiB response limit. Disable proxies, redirects,
discovery and external assets.
Use Prometheus remote write 1.0 to the fixture's fixed
`/v1/prometheus/write` path. Filter outbound samples by the WLB.10
catalogue and required histogram suffixes. Use fixed `job` and `instance`
values `wotex-lab` and `workbench`. Reject label collisions and unapproved
dimensions. No URL, port, session, Thing or user identity may become a label.

Use one write shard, queue capacity 2,000, batches of at most 500 samples,
5-second write timeout and bounded backoff from 100 ms to 5 seconds.
Charge the external process and its write-ahead log to a disposable
1 GiB memory and 1 GiB disk budget. Stop on exhaustion. The collector
owns retry and buffering. Lab never resubmits those samples or starts the
direct writer as a fallback. Classify a missing confirmation as uncertain.

## Requirements and transitions

**WLB14-03.** Start a bounded loopback test receiver, then the
Workbench listener and finally the collector. The receiver checks the
writer identity, content encoding, type and remote write version before
decoding each batch. Retain the timestamps, labels and values in memory.
Run this case without a database, dashboard, browser or container engine.
Check readiness separately within 120 seconds. Exercise the thermal
fixture at least twice with a confirmed scrape between runs.
Require at least three successful scrapes and wait at most 60 seconds for
the expected receiver rows. Compare labels, values, units and timestamps
to the scrape and the fixture. The batch gauge reads two rows. The
scenario parse counter and the first test duration bucket each progress
from one to two, then remain at two for the third scrape. A successful
scrape or HTTP write alone cannot satisfy this case.

**WLB14-04.** Only for an explicitly selected dashboard compatibility
check, repeat the workload against the pinned GreptimeDB and Grafana
fixtures. A cached image cannot enable this check. Use a separate
identity for import and provision one read-only viewer for the browser.
Export every catalogue panel in batches of at most 16,
using the existing authorized Workbench download. Compare ids, titles,
units, datasource and query templates before and after import. Through
the Grafana viewer open every imported dashboard at a fixed absolute
time range covering the captures. Scroll each panel into view. Check
its rendered title, unit, expected series or explicit empty state and
absence of datasource errors. Compare at least one populated gauge,
counter rate and histogram p95 with independently calculated expected
values at the displayed precision. Require distinct label sets. Check
the Grafana data response alongside the rendered tooltip or accessible
value. A JSON comparison or screenshot alone cannot pass.

**WLB14-05.** Interrupt scraping, verify failed collection, then
restore it and verify fresh timestamps. Distinguish stale historical
samples from current data using raw receiver timestamps. Verify this
without a dashboard. In the optional browser check, also select an
interval ending before the first capture and require no values.
With the datasource unavailable require a visible error, never a zero
value or silent fallback. Denied viewer access must return no panel data.

## Failure and continuation

Fail the case on credential disclosure, unauthorized requests, unexpected
outbound traffic, missing panels or unmatched data. Apply a ten-minute
overall deadline, at most 15 seconds per panel within it and 15 seconds
separately for cleanup. Stop browser contexts, the collector and owned
services, remove temporary credentials and storage and verify port and
process release after success, timeout and owner death. Service outage
must leave room operation and approval policy unchanged. No interactive
sign-in, public endpoint or hosted dashboard is required.

## Entry and acceptance

Freeze read-only sample configuration and expected series under
`hosts/workbench/test/support/`. Pin the exact binary and image digests
and Playwright revision. Run T1, T2, the scrape portion of T4 and T5
independently of Grafana. T5 additionally selects the simulated room.
The optional T3 and browser portion of T4 use the Grafana cohort helper
and `PhoenixTest.Playwright.Case` in `hosts/workbench/test/e2e/`.
Record results separately. Neither profile adds a CI or release gate.

| Case | Requirements | Stimulus and falsifier | Evidence |
| --- | --- | --- | --- |
| WLB14-T1 | 01–02 | Try conflicting writers, invalid tokens, session cookies, wrong endpoint and extra labels. Count no duplicate writer and no unauthorized measurements. | Host and collector |
| WLB14-T2 | 02–03 | Compare the thermal workload with stored raw series. Reject missing buckets, swapped labels, timestamp drift or a successful write without rows. | Local agent and in-memory receiver |
| WLB14-T3 | 03–04 | Verify all panels and the three populated types. Alter a query, unit and datasource separately. Each mutation must fail the comparison. | Optional Chromium |
| WLB14-T4 | 04–05 | Select an empty range, stop scraping, restore it, deny the viewer and stop the database separately. Distinguish empty, stale, denied and failed queries. | Receiver and optional Chromium |
| WLB14-T5 | 01–05 | Stop the collector during a room read and kill the harness owner during startup. Check session isolation, absence of an Action and complete resource release. | Simulated room and local agent |

## Sources and decisions

Use [Prometheus 3.13.7 configuration](https://github.com/prometheus/prometheus/blob/v3.13.7/docs/configuration/configuration.md)
for the pinned fixture and [remote write 1.0](https://prometheus.io/docs/specs/prw/remote_write_spec/)
for transport. The fixture moves from the original 3.5.0 proposal to
3.13.7 after [advisory review](https://github.com/prometheus/prometheus/security/advisories/GHSA-8rm2-7qqf-34qm). Reuse the WLB.10 Grafana 13.2.2, GreptimeDB 1.1.4 and PromEx
1.12.0 baseline. Record the repository commit, package, configuration
digest without secrets, tool identities, browser observations, queries
and results under the [qualification runbook](../plans/qualification.md).
