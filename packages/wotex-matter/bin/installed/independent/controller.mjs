// Isolated software peer for the pinned SDK fixture. No operational credentials.
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";
import { readFile, writeFile, unlink } from "node:fs/promises";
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
import { AccessControl } from "@matter/main/clusters/access-control";
import { GroupKeyManagement } from "@matter/main/clusters/group-key-management";
import { Groups } from "@matter/main/clusters/groups";
import { OperationalCredentials } from "@matter/main/clusters/operational-credentials";
import { ScenesManagement } from "@matter/main/clusters/scenes-management";
import { Invoke, PeerAckMissingError, PeerLeftError, PeerSet, Read, Subscribe, Write } from "@matter/main/protocol";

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

async function pair(controller, secondary = false, multi = false) {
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
  const setup = secondary ? JSON.parse(await readFile("/run/window.json", "utf8")) :
    { discriminator: 3840, passcode: 20202021 };
  if (secondary) await unlink("/run/window.json");
  const peer = await controller.peers.commission({
    id: "bridge",
    discriminator: setup.discriminator,
    passcode: setup.passcode,
    discoveryCapabilities: { onIpNetwork: true },
    nodeId: NodeId(secondary ? 780002n : 780001n),
    timeout: Seconds(24),
    autoStateInitialize: multi && !secondary,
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
  return peer;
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
    await exercise((await pair(controller)).interaction);
  } finally {
    await controller.close();
  }
}

// An explicit case uses the same pinned client and attestation rules. Only
// non-secret observations go to stdout. The second passcode stays on tmpfs.
function attribute(cluster, attributes, value, version) {
  return Write(Write.Attribute({
    cluster, attributes, value, version, endpoint: cluster === OnOff ? 3 : 0,
  }));
}

function keyRequest(bytes) {
  return Invoke({ endpoint: 0, cluster: GroupKeyManagement, command: "keySetWrite",
    fields: { groupKeySet: {
      groupKeySetId: 1, groupKeySecurityPolicy: 0, groupKeyMulticastPolicy: 0,
      epochKey0: bytes, epochStartTime0: 946684800000001n,
      epochKey1: null, epochStartTime1: null, epochKey2: null, epochStartTime2: null,
    } },
  });
}

function acl(restrict) {
  const targets = restrict ? [{ endpoint: 0, cluster: null, deviceType: null }] : null;
  return attribute(AccessControl, "acl", [{
    fabricIndex: 2, privilege: 5, authMode: 2, subjects: [770002n], targets,
  }]);
}

function mapping(fabricIndex) {
  return attribute(GroupKeyManagement, "groupKeyMap", [{ groupId: 7, groupKeySetId: 1, fabricIndex }]);
}

function command(step) {
  const group = { groupId: 7 };
  const scene = { ...group, sceneId: 1 };
  const commands = {
    on: [OnOff, "on"], off: [OnOff, "off"],
    "acl-on": [OnOff, "on"], "denied-on": [OnOff, "on"],
    interrupted: [OnOff, "on"],
    add: [Groups, "addGroup", { ...group, groupName: "" }],
    members: [Groups, "getGroupMembership", { groupList: [] }],
    "denied-view": [Groups, "viewGroup", group],
    remove: [Groups, "removeGroup", group],
    store: [ScenesManagement, "storeScene", scene],
    scene: [ScenesManagement, "viewScene", scene],
    "scene-absent": [ScenesManagement, "viewScene", scene],
    recall: [ScenesManagement, "recallScene", scene],
    "remove-scene": [ScenesManagement, "removeScene", scene],
    evict: [OperationalCredentials, "removeFabric", { fabricIndex: 2 }],
  };
  const [cluster, name, fields] = commands[step];
  return Invoke({ endpoint: step === "evict" ? 0 : 3, cluster, command: name, fields });
}

function vectors() {
  const write = attribute(OnOff, "startUpOnOff", 2, 42).writeRequests;
  assert.equal(write.length, 1);
  assert.equal(write[0].dataVersion, 42);
  assert.equal(write[0].path.attributeId, 0x4003);
  assert.equal(acl(true).writeRequests.length, 1);
  assert.equal(mapping(1).writeRequests.length, 2);
  assert.equal(keyRequest(randomBytes(16)).invokeRequests[0].commandPath.clusterId, 63);
  for (const [step, clusterId, commandId] of [
    ["on", 6, 1], ["off", 6, 0], ["add", 4, 0], ["members", 4, 2],
    ["remove", 4, 3], ["store", 98, 4], ["scene", 98, 1],
    ["recall", 98, 5], ["remove-scene", 98, 2], ["evict", 62, 10],
  ]) {
    const path = command(step).invokeRequests[0].commandPath;
    assert.deepEqual(path, { endpointId: step === "evict" ? 0 : 3, clusterId, commandId });
  }
}

async function one(chunks) {
  const items = [];
  for await (const chunk of chunks) {
    for await (const item of chunk) {
      assert.equal(items.length, 0);
      items.push(item);
    }
  }
  assert.equal(items.length, 1);
  return items[0];
}

async function get(io, path) {
  const response = await one(io.read({ ...Read({ attributes: [path] }),
    includeKnownVersions: true, timeout: Seconds(8) }));
  checkValue(response, path);
  return [response.value, response.version];
}

async function put(io, request) {
  const results = await io.write(request);
  assert.equal(results.length, request.writeRequests.length);
  for (const [i, result] of results.entries()) {
    assert.equal(result.kind, "attr-status");
    for (const key of ["endpointId", "clusterId", "attributeId"]) {
      assert.equal(result.path[key], request.writeRequests[i].path[key]);
    }
    assert.equal(result.status, results[0].status);
  }
  return results[0].status;
}

async function execute(io, request) {
  const result = await one(io.invoke(request));
  const path = request.invokeRequests[0].commandPath;
  assert.equal(result.path.endpointId, path.endpointId);
  assert.equal(result.path.clusterId, path.clusterId);
  if (result.kind === "cmd-status") {
    assert.equal(result.path.commandId, path.commandId);
    return [result.status, []];
  }
  assert.equal(result.kind, "cmd-response");
  const data = result.data;
  if (path.clusterId === 62) {
    assert.equal(result.path.commandId, 8);
    return [data.statusCode, [data.fabricIndex]];
  }
  assert.equal(result.path.commandId, path.commandId);
  if (path.clusterId === 4 && path.commandId === 2) return [0, data.groupList];
  if (path.clusterId === 4) return [data.status, [data.groupId]];
  assert.equal(path.clusterId, 98);
  const fields = [data.groupId, data.sceneId];
  if (path.commandId === 1 && data.status === 0) {
    const onOff = data.extensionFieldSetStructs.filter(field => field.clusterId === 6);
    assert.equal(onOff.length, 1);
    const values = onOff[0].attributeValueList.filter(field => field.attributeId === 0);
    assert.equal(values.length, 1);
    fields.push(values[0].valueUnsigned8);
  }
  return [data.status, fields];
}

async function observe(io, reports) {
  return io.subscribe({
    ...Subscribe({ attributes: [light], minIntervalFloor: Seconds(0), maxIntervalCeiling: Seconds(5) }),
    includeKnownVersions: true, timeout: Seconds(8), sustain: false,
    async updated(chunks) {
      for await (const chunk of chunks) {
        for await (const report of chunk) {
          checkValue(report, light);
          assert(reports.length < 8);
          reports.push([report.value, report.version]);
        }
      }
    },
  });
}

async function sequence(id, who, generationString) {
  assert.match(id, /^WMA10-T[1-5]$/);
  assert(["a", "b"].includes(who));
  const secondary = who === "b";
  const generation = Number(generationString);
  const controller = await ServerNode.create(
    ServerNode.RootEndpoint.with(ControllerBehavior, DclBehavior), {
      id: "bridge-" + who, network: { port: secondary ? 5904 : 5903, ipv4: true },
      controller: { adminFabricId: FabricId(secondary ? 56n : 55n),
        adminNodeId: NodeId(secondary ? 770002n : 770001n), ble: false },
      dcl: { offline: true, acceptTestCertificates: true, fetchGithubCertificates: false },
    },
  );
  let peer, sub, previous = 0;
  const reports = [];

  async function perform(step, version) {
    if (step === "close") {
      await controller.close();
      return [0, []];
    }
    const io = peer?.interaction;
    switch (step) {
      case "pair":
        peer = await pair(controller, secondary, true);
        break;
      case "resume":
        await controller.start();
        assert.equal(controller.lifecycle.isOnline, true);
        peer = controller.peers.get("bridge");
        assert(peer?.lifecycle.isCommissioned);
        break;
      case "window": {
        const { passcode, discriminator } = await peer.openEnhancedCommissioningWindow(Seconds(180));
        await writeFile("/run/window.json", JSON.stringify({ passcode, discriminator }), { mode: 0o600, flag: "wx" });
        break;
      }
      case "light": case "baseline": return [0, await get(io, light)];
      case "sensor": return [0, await get(io, sensor)];
      case "startup": return [0, await get(io, { ...light, attributeId: 0x4003 })];
      case "watch":
        sub = await observe(io, reports);
        assert.equal(sub.isClosed, false);
        assert.equal(reports.length, 1);
        return [0, reports.shift()];
      case "report":
        for (let i = 0; i < 100 && !reports.length; i++) await wait(50);
        assert.equal(reports.length, 1);
        return [0, reports.shift()];
      case "cancel":
        sub.close();
        assert.equal(sub.isClosed, true);
        break;
      case "quiet":
        assert.equal(sub.isClosed, true);
        assert.equal(reports.length, 0);
        break;
      case "restrict": case "restore":
        return [await put(io, acl(step === "restrict")), []];
      case "fresh": case "stale":
        assert(Number.isInteger(version));
        return [await put(io, attribute(OnOff, "startUpOnOff", step === "fresh" ? 2 : 1, version)), []];
      case "provision": {
        const [status] = await execute(io, keyRequest(randomBytes(16)));
        assert.equal(status, 0);
        return [await put(io, mapping(secondary ? 2 : 1)), []];
      }
      case "fabrics": {
        const [count] = await get(io, {endpointId: 0, clusterId: 62, attributeId: 3});
        return [0, [count]];
      }
      case "present": case "removed": {
        assert(controller.lifecycle.isOnline);
        // Probe only the existing session. A's authenticated fabric counts
        // and positive probes bracket B's negative observation.
        const abort = AbortSignal.timeout(5_500);
        const reachable = await io.probe({maxRetransmissions: 1, suppressPeerLoss: true, abort});
        if (step === "removed") {
          assert.equal(reachable, false);
          const link = peer.env.get(PeerSet).get(peer.peerAddress);
          assert(link);
          await peer.disable();
          assert(peer.state.network.isDisabled);
          await link.disconnect(new PeerLeftError());
          assert.equal(link.hasSession, false);
        }
        return [0, [reachable]];
      }
      case "interrupted":
        await assert.rejects(execute(io, command(step)), PeerAckMissingError);
        break;
      default: return execute(io, command(step));
    }
    return [0, []];
  }

  let closed = false;
  try {
    for (;;) {
      const { value } = await incoming.next();
      assert(value && value.length <= 512);
      const { ordinal, step, version } = JSON.parse(value);
      assert(Number.isInteger(ordinal) && ordinal > previous && ordinal <= 256);
      previous = ordinal;
      if (step === "malformed" && id === "WMA10-T5" && secondary) {
        process.stdout.write("{}\n");
        continue;
      }
      const [outcome, observation] = await perform(step, version);
      closed = step === "close";
      const line = JSON.stringify({ case: id, controller: who, generation, observation, ordinal, outcome, step });
      assert(Buffer.byteLength(line) <= 4096);
      process.stdout.write(line + "\n");
      if (closed) return;
    }
  } finally {
    if (!closed) await controller.close();
  }
}

try {
  assert.equal(process.version, "v26.15.1");
  if (process.argv.length === 2) {
    await run();
    process.stdout.write("closed\n");
  } else if (process.argv[2] === "vectors") {
    vectors();
  } else {
    await sequence(...process.argv.slice(2));
  }
} catch {
  process.exitCode = 1;
} finally {
  lines.close();
  process.stdin.unref?.();
}
