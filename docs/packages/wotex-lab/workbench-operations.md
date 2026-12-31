# Operate the Workbench

How to collect metrics from the [Workbench](https://github.com/wotex-project/wotex/blob/main/packages/wotex-lab/hosts/workbench/README.md),
make them available to other programs or people, and run the released container. Everything on this
page is off until you turn it on. A wrong or incomplete setting stops the Workbench from starting.

## Tokens

Several settings on this page take a token. All of them follow the same rules:

- 43 to 128 characters that are safe in a URL. 32 random bytes in base64url without padding give 43.
- Use a different token for each setting.
- Supply it through the secret environment of your process manager. The Workbench never makes one.
- To replace it, restart with a new one.

## Collect metrics

The Workbench and its built-in metrics views run without Grafana, ELK
or a separate metrics server. Collection, storage and export are separate
choices. For local measurements, enable PromEx and optionally keep a
bounded history in memory. For another tool, use the protected scrape
port with a reader that understands Prometheus text 0.0.4.

```sh
WOTEX_LAB_PROMEX=1 WOTEX_PATH_DEPS=1 mix phx.server
```

This collects the 43 Lab metrics of the whole Workbench, not of one browser session. It opens no
port. At most 256 time series are kept; every bucket, sum and count of a histogram is one. Lost and
invalid values are counted. To see the values, call
`PromEx.get_metrics(WotexLabWorkbench.Observability.PromEx)` in an attached IEx session.

Then choose what to do with them:

| Goal | Setting |
| --- | --- |
| Keep the last minutes in memory | `WOTEX_LAB_METRICS_HISTORY=1` |
| Store them in GreptimeDB | `WOTEX_LAB_GREPTIME_URL` |
| Serve the metrics to a compatible reader | `WOTEX_LAB_METRICS_PORT` |
| Let a program query them | `WOTEX_LAB_METRICS_QUERY_PORT` |

### Keep a history in memory

`WOTEX_LAB_METRICS_HISTORY=1` takes a sample every five seconds and keeps at most 120 samples or
8 MiB. It needs `WOTEX_LAB_PROMEX=1`. A restart removes it. A sample that fails is counted and
leaves a gap; it is not repeated.

`metrics_history_options` in the configuration changes `interval_ms`, `max_snapshots`, `max_bytes`
and `max_queries`. Two functions show how it is doing:

- `WotexLabWorkbench.Observability.Sampler.stats()`
- `Wotex.Lab.Metrics.History.stats(WotexLabWorkbench.Observability.Supervisor.History)`

The charts on `/metrics` do not use this history. Each room has its own: at most 120 samples and
1 MiB, taken every five seconds and after each run or approval. It has the metrics of the room and
of the processes that the room started, and is removed with the room.

### Store metrics in GreptimeDB

First create the database. In an attached IEx session:

```elixir
WotexLabWorkbench.Observability.Provisioning.provision("http://127.0.0.1:<port>", database: "wotex_lab")
```

Values are kept for seven days. For another time, add for example `ttl: "30d"`: whole hours or days,
from `1h` to `3650d`. You can run it again to change the time. GreptimeDB removes old values file by
file, so some can stay a little longer.

Then start the Workbench with these settings:

| Setting | Value |
| --- | --- |
| `WOTEX_LAB_PROMEX` | `1` |
| `WOTEX_LAB_GREPTIME_URL` | `http://127.0.0.1:<port>/v1/prometheus/write`, exactly in this form |
| `WOTEX_LAB_GREPTIME_DATABASE` | `wotex_lab`. Without it, values go to `public` |
| `WOTEX_LAB_GREPTIME_TOKEN` | Optional token |

For a GreptimeDB on another computer, change these:

| Setting | Value |
| --- | --- |
| `WOTEX_LAB_GREPTIME_PROFILE` | `hosted` |
| `WOTEX_LAB_GREPTIME_URL` | `https://metrics.example/v1/prometheus/write` |
| `WOTEX_LAB_GREPTIME_AUDIENCE` | `https://metrics.example` |
| `WOTEX_LAB_GREPTIME_TOKEN` | Required |
| `WOTEX_LAB_GREPTIME_CA_CERTFILE` | Optional file with your own certificate authority |

To create the database there, set `WOTEX_LAB_GREPTIME_ADMIN_TOKEN` in the IEx session and call:

```elixir
WotexLabWorkbench.Observability.Provisioning.provision_hosted("https://metrics.example",
  database: "wotex_lab",
  ttl: "30d"
)
```

A private certificate authority goes in `tls_ca_certfile:`.

### Connections to other computers

Every connection to another computer on this page works the same way. The name is looked up again for
each request. If any of the addresses is private, the request is refused. The connection then uses
one of the public addresses and checks the certificate for the name. Redirects are not followed, and
a failed request is not repeated by the HTTP client.

### Let a program scrape the metrics

With `WOTEX_LAB_PROMEX=1`, set `WOTEX_LAB_METRICS_PORT`, for example
`9464`, and `WOTEX_LAB_METRICS_TOKEN`. Send `GET /metrics` on the operator
port with `Authorization: Bearer <token>`. The browser's `/metrics` page
serves a different purpose and its session cookie grants no access here.
The listener returns 503 when collection is unavailable.

It listens on `127.0.0.1` only. Do not forward this port or put a proxy in front of it; use
[another computer](#use-the-ports-from-another-computer) instead. Each request needs a new
connection. There can be eight at once.

### Run an external collector

Enable `WOTEX_LAB_PROMEX=1`, set the port and token above, then set
`WOTEX_LAB_EXTERNAL_COLLECTOR=1`. Leave `WOTEX_LAB_GREPTIME_URL` unset.
The Workbench refuses a second writer or remote scrape transport. It
serves only Lab catalogue series with approved dimensions on this port.
The operator chooses and runs the reader. A reader can consume the
response directly without writing to a database. See the
[standalone check](plans/qualification.md#external-collection-without-a-dashboard)
for a working example without dashboard software. The
[OpenTelemetry example](provenance/independent-collector-2026-12.md)
shows how to inspect a local file, compare histogram buckets and
recognise stale samples when the collector loses access.

#### Example with a Prometheus agent

Copy the [collector configuration](../../../packages/wotex-lab/hosts/workbench/test/support/external_collector/prometheus.yml)
to a private directory on the same host. Set the target to the Workbench
scrape port. Set the remote write URL to your receiver's loopback endpoint.
The example uses `/v1/prometheus/write` and HTTP Basic authentication
for the `writer` account. Both the in-memory test receiver and the
optional database fixture accept that configuration.

Place the scrape token in `scrape.token` and a separate writer password
in `writer.token`. Keep both files readable only by the collector.
Start Prometheus 3.13.7 in this directory with a disposable log,
a 1 GiB memory cap and a 1 GiB disk cap.

```sh
prometheus --agent --config.file=prometheus.yml --web.listen-address=127.0.0.1:19091 \
  --storage.agent.path=wal --storage.agent.retention.max-time=15m \
  --storage.remote.flush-deadline=1s
```

Check the target at `/api/v1/targets` and compare receiver timestamps
with a known workload. Write confirmation alone leaves ingestion uncertain.
For shutdown, stop Prometheus before the receiver. Remove the disposable
files when the run ends. [Run the browser checks](plans/qualification.md#external-collection-in-chromium)
to verify the exported dashboards with an independent viewer.

### Let a program query the metrics

Set `WOTEX_LAB_METRICS_QUERY_PORT` and `WOTEX_LAB_METRICS_QUERY_TOKEN`, and turn on the history in
memory. Then send a query:

```sh
curl -sS -X POST http://127.0.0.1:9465/query \
  -H "Authorization: Bearer $WOTEX_LAB_METRICS_QUERY_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"schema_version":"1.0.0","metric":"nx_operations_total","aggregation":"sum","start_at":"2026-01-01T00:00:00Z","end_at":"2026-01-01T00:05:00Z","step_ms":5000}'
```

| Field | Required |
| --- | --- |
| `schema_version`, `metric`, `aggregation`, `start_at`, `end_at`, `step_ms` | Yes |
| `filters`, `quantile` | No |

The body can have 8,192 bytes and needs a `Content-Length`. One query covers at most six hours, 2,000
points and 256 KiB, and takes at most two seconds. An error is JSON with a `code`.

To query the values in GreptimeDB, set `WOTEX_LAB_GREPTIME_QUERY_URL=http://127.0.0.1:<port>` and send
the same body to `POST /durable/query`. This does not need the history in memory. Three things differ:

- `start_at` must be a multiple of `step_ms` in Unix time.
- Steps must be whole seconds.
- `avg` of a gauge is not possible.

502 means that GreptimeDB refused the query or gave an unexpected answer. 503 means that it, or the
database, is not there.

For a GreptimeDB on another computer:

| Setting | Value |
| --- | --- |
| `WOTEX_LAB_GREPTIME_QUERY_PROFILE` | `hosted` |
| `WOTEX_LAB_GREPTIME_QUERY_URL` | `https://metrics.example` |
| `WOTEX_LAB_GREPTIME_QUERY_TOKEN` | Required |
| `WOTEX_LAB_GREPTIME_QUERY_CA_CERTFILE` | Optional file with your own certificate authority |

### Use the ports from another computer

This applies to both ports. Clients need a certificate, a permitted address and their token.

| Setting | Value |
| --- | --- |
| `WOTEX_LAB_METRICS_TRANSPORT` | `remote` |
| `WOTEX_LAB_METRICS_BIND` | Address to listen on, such as `10.0.4.12` |
| `WOTEX_LAB_METRICS_TLS_CERTFILE`, `WOTEX_LAB_METRICS_TLS_KEYFILE` | Certificate and key of the server |
| `WOTEX_LAB_METRICS_TLS_CLIENT_CACERTFILE` | Certificate authority of the clients |
| `WOTEX_LAB_METRICS_ALLOW` | Up to 16 networks, such as `10.0.4.0/24,2001:db8:4::/48` |

Only TLS 1.3 is accepted, with SHA-256 or stronger signatures. Forwarding headers are ignored, so
clients must connect directly.

### Query from IEx

In an attached IEx session, you can query the history in memory. The process that calls `open/1` owns
the access, and only it can use it.

```elixir
alias WotexLabWorkbench.Observability.Inspection
alias Wotex.Lab.Metrics.Gateway

{:ok, access} = Inspection.open()
monitor = Process.monitor(access)
now = DateTime.utc_now()
{:ok, reference} = Gateway.query(access, %{
  "schema_version" => "1.0.0",
  "metric" => "nx_operations_total",
  "aggregation" => "sum",
  "start_at" => DateTime.to_iso8601(DateTime.add(now, -60, :second)),
  "end_at" => DateTime.to_iso8601(now),
  "step_ms" => 5_000
})
receive do
  {:metric_query, ^access, ^reference, result} -> result
  {:DOWN, ^monitor, :process, ^access, _reason} -> {:error, :inspection_unavailable}
after
  3_000 -> Gateway.cancel(access, reference)
end
:ok = Gateway.revoke(access)
Process.demonitor(monitor, [:flush])
```

An access ends after 30 seconds or 12 queries, and runs at most two queries at once. `open/1` accepts
`ttl_ms` (up to 60,000), `max_calls` (up to 128) and stricter `query_limits`. Monitor it as shown: if it
ends early, no answer comes.

### Use the panels in Grafana

The built-in `/metrics` page shows the definitions, queries and units.
For optional Grafana compatibility, choose 1 to 16 panels and download
`/metrics/dashboard.json`. The file contains query templates only. If
you import it, select a Prometheus-compatible data source. Missing
values stay empty. The Workbench never contacts a dashboard service.

## Ask questions on this computer

The Workbench can ask an AI model about the metrics and runs of a room. This profile is for your own
computer only.

```console
WOTEX_LAB_PROMEX=1 \
WOTEX_LAB_METRICS_HISTORY=1 \
WOTEX_LAB_BEAMLENS=trusted-local \
WOTEX_LAB_BEAMLENS_PROVIDER=codex_then_ollama \
mix phx.server
```

| Provider | What happens |
| --- | --- |
| `codex_then_ollama` | Uses Codex with your ChatGPT login, then the local model `qwen3.5:4b-q4_K_M`. Data leaves this computer |
| `ollama` | Uses only Ollama. Data stays on this computer if the address of Ollama is local |

No model is downloaded, and a Codex API key is not used. Codex runs once per question, in an empty
directory, without tools, search or network access.

The question goes out with the selected run and the previous run of the same experiment. BeamLens adds
the name of the computer, its operating system, how long it has been running and the time. The page
lists this before you send.

One question runs at a time in the whole Workbench, for at most 30 seconds. The model cannot do an
Action. A finding is shown only if it names the digest of data that the model received. Others are
left out and counted. Links from the model are ignored.

## Give others access

With this profile, other people or programs can query metrics and ask questions over HTTPS. Each of
them is a tenant with its own token and sees only its own metrics. It reads from GreptimeDB, so set up
the [query settings](#let-a-program-query-the-metrics) first.

### 1. Build the worker

Each question runs in a separate program. Build and check it from the root of the repository:

```console
mix pkg wotex-lab wotex.lab.hosted.build \
  --workspace /srv/wotex/hosted-investigation \
  --runtime /opt/erlang/bin/escript

mix pkg wotex-lab wotex.lab.hosted.check \
  --workspace /srv/wotex/hosted-investigation \
  --runtime /opt/erlang/bin/escript
```

The build uses no network and needs the exact Erlang, Elixir and Rust versions of this repository. It
writes the programs to `output/bin` and their digests to `native-build.json`. You can copy the
programs, but leave `escript` in its Erlang installation.

### 2. List the tenants

```json
{
  "schema_version": "wotex-lab-hosted-tenants/v1",
  "tenants": [
    {
      "id": "tenant-a",
      "instance": "tenant-a-metrics",
      "token_sha256": "sha256:0000000000000000000000000000000000000000000000000000000000000000"
    }
  ]
}
```

`token_sha256` is the SHA-256 of the token, in lowercase. Give the token itself only to the tenant. IDs,
instances and tokens must all be different.

### 3. Set the permissions

| File | Permission |
| --- | --- |
| Tenant file and TLS key | Only the account of the Workbench |
| Certificate, runner, worker and `escript` | Not writable by the group or others |
| Work directory | A real directory, only for the account of the Workbench |

### 4. Start it

```console
WOTEX_LAB_HOSTED_PORT=4443 \
WOTEX_LAB_HOSTED_BIND=0.0.0.0 \
WOTEX_LAB_HOSTED_TLS_CERTFILE=/etc/wotex/tls/server.pem \
WOTEX_LAB_HOSTED_TLS_KEYFILE=/etc/wotex/tls/server-key.pem \
WOTEX_LAB_HOSTED_TENANTS_FILE=/etc/wotex/hosted-tenants.json \
WOTEX_LAB_HOSTED_PROVIDER=codex_then_ollama \
WOTEX_LAB_HOSTED_RUNNER=/srv/wotex/hosted-investigation/output/bin/wotex-hosted-investigation-runner \
WOTEX_LAB_HOSTED_RUNNER_SHA256=sha256:<full-runner-digest> \
WOTEX_LAB_HOSTED_ESCRIPT=/opt/erlang/bin/escript \
WOTEX_LAB_HOSTED_ESCRIPT_SHA256=sha256:<full-runtime-digest> \
WOTEX_LAB_HOSTED_WORKER=/srv/wotex/hosted-investigation/output/bin/wotex-lab-hosted-worker \
WOTEX_LAB_HOSTED_WORKER_SHA256=sha256:<full-worker-digest> \
WOTEX_LAB_HOSTED_WORK_ROOT=/var/lib/wotex/hosted-work \
mix phx.server
```

Use `WOTEX_LAB_HOSTED_PROVIDER=ollama` to never use Codex. `WOTEX_LAB_HOSTED_PROVIDER_URL` and
`WOTEX_LAB_HOSTED_QUERY_URL` are only needed if the Workbench is not on `PORT`; they must be local.

| Request | Body |
| --- | --- |
| `POST /v1/query` | A query as above. It cannot choose the instance or database |
| `POST /v1/investigations` | `prompt`, `current` and `baseline` |

An error is JSON with a `code` and `message`. Only 429 and the statuses from 502 are worth trying again:
400 and 422 mean that the request itself has to change.

Nothing else is available on this port. The worker gets no token of a tenant, of GreptimeDB or of the
AI provider. The limits are in
[WLB.10](specs/WLB.10-metrics-storage-and-ai-inspection.md#public-tenant-gateway).

## Send traces and errors

`WOTEX_LAB_OTLP_URL=http://127.0.0.1:<port>/v1/otlp` sends OpenTelemetry spans and exception logs to
GreptimeDB. It does not need `WOTEX_LAB_PROMEX`. `WOTEX_LAB_OTLP_DATABASE` chooses the database.

A span has the component, operation, result, profile and kind of exception. It has no names of Things,
no values and no error texts. At most 512 records of each kind wait. They are sent every five seconds
and dropped if that fails, so do not use them as a complete record.

For another computer:

| Setting | Value |
| --- | --- |
| `WOTEX_LAB_OTLP_PROFILE` | `hosted` |
| `WOTEX_LAB_OTLP_URL` | `https://traces.example/v1/otlp` |
| `WOTEX_LAB_OTLP_AUDIENCE` | `https://traces.example` |
| `WOTEX_LAB_OTLP_TOKEN` | Required |
| `WOTEX_LAB_OTLP_CA_CERTFILE` | Optional file with your own certificate authority |

## Control API

`/api/v1` gives programs access to a session, with the token of that session.

| Operation | Available |
| --- | --- |
| List the experiments and metrics | Always |
| `readEvidence`, `readRun`, `queryMetrics` | Always. `queryMetrics` covers at most one hour |
| `startRun`, `cancelRun`, `approveDecision` | Only with `WOTEX_LAB_CONTROL_MUTATIONS=1`. Otherwise 403 `mutations_disabled` |

A request that changes something needs:

- the token of the session and an `Idempotency-Key`;
- a JSON body of at most 4,096 bytes, with a `deadline_ms` from 1 to 30,000;
- no `Origin` header, or the origin of the Workbench.

If you send the same request with the same key again, you get the first result, with the header
`Idempotent-Replayed: true`. An approval must repeat all details of the decision, and the room checks it
again. Each session can make 30 changes per minute, one at a time; the whole Workbench runs eight at once.
The details are in
[WLB.07](specs/WLB.07-cookbooks-and-machine-interfaces.md#http-control-mutations).

## Run the container

`Dockerfile` builds the released Workbench with the packages from Hex. It runs as user 65532 and writes
only to `/tmp` and `/var/lib/wotex-lab`.

```sh
docker run --rm --pull never --read-only --tmpfs /tmp:rw,noexec,nosuid,size=64m \
  --tmpfs /var/lib/wotex-lab:rw,noexec,nosuid,size=64m \
  --memory 512m --cpus 1 --pids-limit 256 -p 127.0.0.1:4000:4000 \
  --cap-drop ALL --security-opt no-new-privileges \
  -e SECRET_KEY_BASE -e PHX_HOST=localhost wotex-lab-workbench:candidate
```

`/healthz` says whether the necessary processes run. It starts no session. How to check an image is in
[Test the Workbench](workbench-testing.md#check-the-container).
