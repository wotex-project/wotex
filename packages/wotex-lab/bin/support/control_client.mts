// Runs in a fresh project containing only the installed package and the checks.
// Report a fixed step number. Assertion errors can include the request body.
import assert from "node:assert/strict";
import { once } from "node:events";
import { createInterface } from "node:readline";
import { ControlApiError, WotexLabClient, type MetricQuery } from "@wotex/lab-client";

const mutation = (idempotencyKey: string) => ({ idempotencyKey });

const refused = (status: number, code: string) => (error: unknown) =>
  error instanceof ControlApiError && error.status === status && error.body?.code === code;

const simulate = { experimentId: "smart_room" };
const watchdog = setTimeout(() => process.exit(90), 40_000);
let step = 10;

try {
  const io = createInterface({ input: process.stdin, terminal: false });
  const [line] = await once(io, "line");
  io.close();
  process.stdin.unref();
  const { port, sessionToken, otherToken } = JSON.parse(line);
  assert(Number.isSafeInteger(port) && port > 0 && port <= 65535);
  const baseUrl = "http://127.0.0.1:" + port + "/api/v1";
  const client = new WotexLabClient({ baseUrl, sessionToken });
  const other = new WotexLabClient({ baseUrl, sessionToken: otherToken });

  step = 20;
  const { scenarios } = await client.listScenarios();
  const thermal = await client.readScenario("thermal-nx");
  assert.deepEqual(thermal, scenarios.find((item) => item.id === "thermal-nx"));
  const catalogue = await client.readMetricsCatalogue();
  const definition = catalogue.metrics.find((item) => item.name === "wotex_lab_nx_operations_total");
  assert(definition);
  const { id: metric } = definition;
  assert.equal(metric, "nx_operations_total");
  assert.equal(definition.kind, "counter");
  assert.equal(definition.scope, "instance");
  assert.equal(definition.buckets, null);

  step = 30;
  const start = { experimentId: "thermal", parameters: { backend: "binary" } };
  const key = mutation("thermal");
  const result = await client.startRun(start, key);
  assert.equal(result.status, "completed");
  assert(result.record_digest);
  assert.match(result.record_digest, /^sha256:[a-f0-9]{64}$/);
  assert.deepEqual(await client.startRun(start, key), result);
  await assert.rejects(client.startRun(simulate, key), refused(422, "idempotency_key_reused"));

  step = 40;
  assert.deepEqual(await client.readRun(result.id), result);
  await assert.rejects(other.readRun(result.id), refused(404, "unknown_run"));
  const evidence = await client.readEvidence(result.record_digest);
  assert.equal(evidence.scenario_id, "thermal");

  step = 50;
  const now = Math.floor(Date.now() / 5000) * 5000;
  const query: MetricQuery = {
    metric,
    aggregation: "sum",
    startAt: new Date(now - 60_000).toISOString(),
    endAt: new Date(now + 5000).toISOString(),
    stepMs: 5000,
  };
  const metrics = await client.queryMetrics(query);
  await assert.rejects(
    client.queryMetrics({ ...query, metric: definition.name }),
    refused(400, "invalid_request"),
  );
  assert.equal(metrics.source, "ets_history");
  assert.equal(metrics.metric, metric);
  assert(metrics.points.length > 0);

  step = 60;
  const run = await client.startRun(simulate, mutation("first"));
  assert.equal(run.status, "awaiting_approval");
  assert(run.decision);
  const cancelled = await client.cancelRun(run.id, mutation("cancel"));
  assert.equal(cancelled.status, "cancelled");
  assert.equal(cancelled.decision, null);
  await assert.rejects(
    client.approveDecision(run.id, run.decision, mutation("late")),
    refused(409, "not_approvable"),
  );

  step = 70;
  const next = await client.startRun(simulate, mutation("second"));
  assert.equal(next.status, "awaiting_approval");
  const { decision } = await client.readRun(next.id);
  assert(decision);
  assert.deepEqual(decision, next.decision);
  const approve = () => client.approveDecision(next.id, decision, mutation("approve"));
  const done = await approve();
  assert.equal(done.status, "dispatched");
  assert.deepEqual(done.effect, decision.input);
  assert.deepEqual(await approve(), done);
} catch {
  process.exitCode = step;
} finally {
  clearTimeout(watchdog);
}
