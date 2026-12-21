// Isolated software peer for the pinned SDK fixture. No operational credentials.
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { createInterface } from "node:readline";
import { setTimeout as wait } from "node:timers/promises";
import {
  ControllerBehavior,
  DclBehavior,
  FabricId,
  Logger,
  LogLevel,
  NodeId,
  Seconds,
  ServerNode,
} from "@matter/main";
import { OnOff } from "@matter/main/clusters/on-off";
import { Invoke, Read, Subscribe } from "@matter/main/protocol";

const light = { endpointId: 3, clusterId: 6, attributeId: 0 };
const sensor = { endpointId: 4, clusterId: 1026, attributeId: 0 };
const lines = createInterface({ input: process.stdin, terminal: false });
const incoming = lines[Symbol.asyncIterator]();
Logger.level = LogLevel.FATAL;

async function step(name, expected) {
  process.stdout.write(name + "\n");
  const reply = await incoming.next();
  assert.equal(reply.value, expected);
}

async function pair(controller) {
  await controller.act(async agent => {
    const store = agent.dcl.certificateService;
    await store.construction;
    assert.equal(store.offline, true);
    assert.equal(store.acceptsTestCertificates, true);

    for (const id of ["FFF1", "NoVID"]) {
      const der = await readFile("/payload/paa/Chip-Test-PAA-" + id + "-Cert.der");
      assert.equal(await store.addCertificate(der, "PAA"), true);
    }
  });

  // The SDK uses a test declaration. Its device certificate predates this
  // fresh, offline trust store. Refuse every other finding, including warnings.
  let checked = false;
  const peer = await controller.peers.commission({
    id: "bridge",
    discriminator: 3840,
    passcode: 20202021,
    discoveryCapabilities: { onIpNetwork: true },
    nodeId: NodeId(780001n),
    timeout: Seconds(24),
    autoStateInitialize: false,
    autoSubscribe: false,
    onAttestationFailure(findings) {
      assert.equal(checked, false);
      assert.deepEqual(
        findings.map(f => [f.type, f.level]).sort(),
        [["CertificationTypeTest", "info"], ["PaaTrustStoreTimeMismatch", "info"]],
      );
      checked = true;
      return true;
    },
  });
  assert.equal(checked, true);
  assert.equal(peer.lifecycle.isCommissioned, true);
  return peer.interaction;
}

function checkValue(report, path) {
  assert.equal(report.kind, "attr-value");
  for (const key of ["endpointId", "clusterId", "attributeId"]) {
    assert.equal(report.path[key], path[key]);
  }
  assert(Number.isInteger(report.version) && report.version >= 0 && report.version <= 0xffffffff);
}

async function read(connection, path, value) {
  const request = {
    ...Read({ attributes: [path] }),
    includeKnownVersions: true,
    timeout: Seconds(8),
  };
  const versions = [];
  for await (const chunk of connection.read(request)) {
    for await (const response of chunk) {
      checkValue(response, path);
      assert.equal(response.value, value);
      versions.push(response.version);
    }
  }
  assert.equal(versions.length, 1);
  return versions[0];
}

async function invoke(connection, command, status) {
  const request = Invoke({ endpoint: 3, cluster: OnOff, command });
  const results = [];
  for await (const chunk of connection.invoke(request)) {
    for await (const result of chunk) {
      assert.equal(result.kind, "cmd-status");
      assert.equal(result.path.endpointId, 3);
      assert.equal(result.path.clusterId, 6);
      assert.equal(result.path.commandId, command === "on" ? 1 : 0);
      results.push(result.status);
    }
  }
  assert.deepEqual(results, [status]);
}

async function exercise(connection) {
  await read(connection, light, false);
  await read(connection, sensor, 2100);
  const reports = [];
  const subscription = await connection.subscribe({
    ...Subscribe({
      attributes: [light],
      minIntervalFloor: Seconds(0),
      maxIntervalCeiling: Seconds(5),
    }),
    includeKnownVersions: true,
    timeout: Seconds(8),
    sustain: false,
    async updated(data) {
      for await (const chunk of data) {
        for await (const report of chunk) reports.push(report);
      }
    },
  });
  try {
    assert.equal(subscription.isClosed, false);
    assert(Number.isInteger(subscription.subscriptionId));
    assert.equal(reports.length, 1);
    checkValue(reports[0], light);
    assert.equal(reports[0].value, false);
    await step("subscribed", "on");
    await invoke(connection, "on", 0);
    const enabled = await read(connection, light, true);
    for (let i = 0; i < 100 && reports.length < 2; i++) await wait(50);
    assert.equal(reports.length, 2);
    checkValue(reports[1], light);
    assert.equal(reports[1].value, true);
    assert.notEqual(reports[0].version, enabled);
    assert.equal(reports[1].version, enabled);
    await step("changed", "deny");
    await invoke(connection, "off", 0x7e);
    await step("refused", "allow");
    assert.equal(await read(connection, light, true), enabled);
  } finally {
    subscription.close();
  }
  assert.equal(subscription.isClosed, true);
  await invoke(connection, "off", 0);
  assert.notEqual(await read(connection, light, false), reports[1].version);
  await wait(300);
  assert.equal(reports.length, 2);
}

async function run() {
  const controller = await ServerNode.create(
    ServerNode.RootEndpoint.with(ControllerBehavior, DclBehavior),
    {
      id: "bridge-peer",
      network: { port: 5903, ipv4: true },
      controller: { adminFabricId: FabricId(55n), adminNodeId: NodeId(770001n), ble: false },
      dcl: { offline: true, acceptTestCertificates: true, fetchGithubCertificates: false },
    },
  );
  try {
    await exercise(await pair(controller));
  } finally {
    await controller.close();
  }
}

try {
  assert.equal(process.version, "v26.15.1");
  await run();
  process.stdout.write("closed\n");
} catch {
  process.exitCode = 1;
} finally {
  lines.close();
  process.stdin.unref();
}
