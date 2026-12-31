# Read the Workbench metrics with OpenTelemetry

An operator can test a second reader against the [same protected
endpoint](../workbench-operations.md#run-an-external-collector) used
by the Prometheus agent. This example writes a short, local capture.
It needs no database, browser, dashboard or remote destination. The
collector is a separate operator tool. Leave it out of the application,
CI and deployment unless you choose to run it.

## Make a short capture

Use a private working directory on the same host as the Workbench.
Enable the protected listener and the external collector option in
the [operator guide](../workbench-operations.md#run-an-external-collector).
Use a fresh test token. Put it in `scrape.token`, readable only by the
collector account, and keep it out of arguments and logs.

Save this example as `observer.yaml` in that directory. Replace `9464`
with the selected loopback port. The [Prometheus receiver](https://github.com/open-telemetry/opentelemetry-collector-contrib/blob/v0.167.0/receiver/prometheusreceiver/README.md)
keeps the thermal scenario metrics, including row quality, mask
coverage and queue depth. The resource processor removes endpoint coordinates. The [file exporter](https://github.com/open-telemetry/opentelemetry-collector-contrib/blob/v0.167.0/exporter/fileexporter/README.md)
writes one JSON record per line.

```yaml
receivers:
  prometheus:
    config:
      global:
        scrape_interval: 5s
        scrape_timeout: 2s
      scrape_configs:
        - job_name: wotex-lab
          metrics_path: /metrics
          scrape_protocols: [PrometheusText0.0.4]
          honor_labels: false
          honor_timestamps: false
          follow_redirects: false
          proxy_from_environment: false
          body_size_limit: 1MB
          authorization:
            type: Bearer
            credentials_file: scrape.token
          static_configs:
            - targets: ["127.0.0.1:9464"]
              labels:
                instance: workbench
          metric_relabel_configs:
            - source_labels: [__name__]
              action: keep
              regex: 'wotex_lab_(scenario_operations_total|scenario_duration_seconds_(bucket|count|sum)|nx_(operations_total|duration_seconds_(bucket|count|sum)|rows_total|mask_observed_ratio|quality_mean_ratio|queue_depth|batch_(rows|width|fill_ratio)))'
processors:
  resource/local:
    attributes:
      - {key: server.address, action: delete}
      - {key: server.port, action: delete}
      - {key: url.scheme, action: delete}
exporters:
  file:
    path: rows.jsonl
    format: json
    flush_interval: 150ms
service:
  telemetry:
    logs:
      level: warn
    metrics:
      level: none
  pipelines:
    metrics:
      receivers: [prometheus]
      processors: [resource/local]
      exporters: [file]
```

Run the collector in that directory. Stop it after the observations.
The file grows while the collector runs.

```sh
otelcol-contrib validate --config observer.yaml
otelcol-contrib --config observer.yaml
```

Inspect `resourceMetrics` in `rows.jsonl`. Check the resource attributes
`service.name=wotex-lab` and `service.instance.id=workbench`. Look for
`up=1` and a current timestamp on each expected sample. A collector
can start before it successfully reads the target. An idle host may
have no thermal values to report.

Compare the rows with a direct authenticated read of `/metrics`.
A gauge is a point value. A counter becomes a monotonic cumulative sum.
Histogram bucket counts in the exported record are per interval. Take
a running total before comparing them with the cumulative text buckets.
Include the final unbounded bucket and compare count and sum separately.
Keep units from the metric names. Treat a data point carrying the
no-recorded-value flag as stale. Discard the temporary token and capture
when finished.

## What ran

On 31 December 2026, the check used `packages/wotex-lab/hosts/workbench`
at `2c470b774bf724990080d183ec2c95a2a2f4ac98` on Darwin ARM64.
The [contrib 0.167.0 release](https://github.com/open-telemetry/opentelemetry-collector-releases/releases/tag/v0.167.0)
archive `otelcol-contrib_0.167.0_darwin_arm64.tar.gz` had SHA-256
`0b4da1f3a069c99d4c065ddead9247c8a10a85c10879b439231ff4057db1b798`.
The executable digest was
`659ab6e089f23835c2ebe4f3ddeb9377256e651374c2fde1eddb838d9ddf1f29`.

A local test started the Workbench observability supervisor with an
ephemeral listener and checked that an anonymous read returned 401.
It ran `Wotex.Lab.Examples.Thermal.run/0` twice, adding one deterministic
200 µs `test` profile observation after each run. It took an authenticated
text reading after each run and compared the translated data against
`Wotex.Lab.Metrics.Exposition.parse/1`. The collector read the first
run before the second began. The test temporarily replaced the collector's
credential file, then restored it. The listener stayed up throughout.

| Read | `up` | Lab series | Batch rows | Parse counter | First test duration bucket |
| --- | ---: | --- | ---: | ---: | ---: |
| 1 | 1 | 17 fresh | 2 | 1 | 1 |
| 2–3 | 1 | 17 fresh | 2 | 2 | 2 |
| 4 | 0 | 17 stale | — | — | — |
| 5 | 0 | 0 | — | — | — |
| 6–7 | 1 | 17 fresh | 2 | 2 | 2 |

The comparator rejected 13 altered captures covering labels, resources,
units, names, gauge values, buckets, counter semantics, timestamps,
duplicates, missing families, stale flags and denied reads. Both processes
stopped. The listener port was closed and neither credential occurred in
the logs or samples. The test covers this reader, workload and version.
It does not establish remote ingestion, dashboard behavior or a
production retention policy.
