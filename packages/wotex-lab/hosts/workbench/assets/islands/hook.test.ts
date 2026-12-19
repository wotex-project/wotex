import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import test from "node:test"
import { createIslandHook, type IslandHookContext, type IslandRuntime } from "$lib/islands/hook.ts"
import type {
  FullSnapshot,
  IslandModule,
  IslandTransport,
  JsonValue,
  PatchEnvelope,
} from "$lib/islands/types.ts"

const {
  snapshot,
  patch: transition,
  next_payload: expected,
} = (
  JSON.parse(
    readFileSync(new URL("../../test/support/island_protocol.json", import.meta.url), "utf8"),
  ) as {
    transition: {
      snapshot: FullSnapshot
      patch: PatchEnvelope
      next_payload: Record<string, JsonValue>
    }
  }
).transition

const fixture = () => {
  const boundary = { dataset: {} as Record<string, string> }
  const handlers = new Map<string, (value: unknown) => void>()
  const events: { name: string; payload: unknown }[] = []
  const connected: boolean[] = []
  const navigation: string[] = []
  const updates: Record<string, JsonValue>[] = []
  const readiness: (() => void)[] = []
  let mounts = 0
  let unmounts = 0
  let transport: IslandTransport | undefined
  const instance = {
    update: (payload: Record<string, JsonValue>) => updates.push(payload),

    setConnected: (value: boolean) => {
      connected.push(value)
      if (value) {
        readiness.splice(0).forEach((ready) => {
          ready()
        })
      }
    },
  }
  const element = {
    ownerDocument: {
      location: {
        href: "https://workbench.test/experiments",
        origin: "https://workbench.test",
        assign: (href: string) => navigation.push(href),
      },
    },

    dataset: {
      wotexIslandSnapshot: Buffer.from(JSON.stringify(snapshot)).toString("base64url"),
      wotexIslandInstance: snapshot.instance_id,
    },

    closest: () => boundary,
  }
  const context = {
    el: element,
    liveSocket: {
      execJS: (_element: Element, command: string) => navigation.push(command),
    },

    pushEvent: async (name: string, payload: unknown) => {
      events.push({ name, payload })
      return { status: "accepted" }
    },

    handleEvent: (name: string, callback: (value: unknown) => void) => {
      handlers.set(name, callback)
      return name
    },

    removeHandleEvent: (name: string) => {
      handlers.delete(name)
    },
  } as unknown as IslandHookContext
  const runtime = {
    load: () => async () => ({ default: () => undefined }),

    mount: (_component: unknown, options: { props: { transport: IslandTransport } }) => {
      mounts += 1
      transport = options.props.transport
      return instance
    },

    unmount: async () => {
      unmounts += 1
    },

    tick: async () => undefined,
  } as unknown as IslandRuntime

  return {
    boundary,
    context,
    runtime,
    handlers,
    events,
    connected,
    instance,
    navigation,
    updates,

    whenConnected: () =>
      new Promise<void>((resolve) => {
        readiness.push(resolve)
      }),

    transport: () => {
      assert.ok(transport)
      return transport
    },

    counts: () => ({ mounts, unmounts }),
  }
}

test("mount/reconnect resynchronizes once, gates commands and destroys only its own handlers", async () => {
  const state = fixture()
  const hook = createIslandHook(state.runtime)
  await Reflect.apply(hook.mounted, state.context, [])
  await Reflect.apply(hook.mounted, state.context, [])
  assert.equal(state.boundary.dataset.wotexIslandState, "mounted")
  assert.equal(state.handlers.size, 2)
  assert.equal(state.counts().mounts, 1)

  Reflect.apply(hook.disconnected, state.context, [])
  assert.equal(state.transport().connected(), false)
  await assert.rejects(state.transport().push("select", { key: "one" }), /disconnected/)
  Reflect.apply(hook.reconnected, state.context, [])
  assert.equal(state.events.length, 1)
  assert.equal(state.events[0].name, `wotex:island:${snapshot.instance_id}:resync`)
  assert.equal(state.transport().connected(), false)

  const resynchronized = state.whenConnected()
  state.handlers.get(`wotex:island:${snapshot.instance_id}:snapshot`)?.(snapshot)
  await resynchronized
  assert.equal(state.transport().connected(), true)
  await state.transport().push("select", { key: "one" })
  assert.equal(state.events.length, 2)

  const lateSnapshot = state.handlers.get(`wotex:island:${snapshot.instance_id}:snapshot`)
  const latePatch = state.handlers.get(`wotex:island:${snapshot.instance_id}:patch`)
  await Reflect.apply(hook.destroyed, state.context, [])
  await Reflect.apply(hook.destroyed, state.context, [])
  assert.equal(state.transport().connected(), false)
  await assert.rejects(state.transport().push("select", { key: "one" }), /disconnected/)
  await lateSnapshot?.(snapshot)
  await latePatch?.({})
  assert.deepEqual(state.counts(), { mounts: 1, unmounts: 1 })
  assert.equal(state.handlers.size, 0)
  assert.equal(state.boundary.dataset.wotexIslandState, "destroyed")
})

test("two mounts keep independent transports, event registrations and cleanup", async () => {
  const first = fixture()
  const second = fixture()
  const mount = first.runtime.mount
  first.runtime.mount = ((component, options) =>
    options.target === first.context.el
      ? mount(component, options)
      : second.runtime.mount(component, options)) as IslandRuntime["mount"]
  const hook = createIslandHook(first.runtime)
  await Reflect.apply(hook.mounted, first.context, [])
  await Reflect.apply(hook.mounted, second.context, [])
  Reflect.apply(hook.disconnected, first.context, [])
  assert.equal(second.transport().connected(), true)
  await Reflect.apply(hook.destroyed, first.context, [])
  assert.equal(first.handlers.size, 0)
  assert.equal(second.handlers.size, 2)
  await Reflect.apply(hook.destroyed, second.context, [])
})

test("destroying an island while its chunk loads prevents a late mount", async () => {
  const state = fixture()
  let release: (() => void) | undefined
  let signalLoading: (() => void) | undefined
  const loading = new Promise<void>((resolve) => {
    signalLoading = resolve
  })
  const loaded = new Promise<void>((resolve) => {
    release = resolve
  })
  state.runtime.load = () => async () => {
    signalLoading?.()
    await loaded
    return { default: () => undefined } as unknown as IslandModule
  }
  const hook = createIslandHook(state.runtime)
  const pending = Reflect.apply(hook.mounted, state.context, [])
  await loading
  await Reflect.apply(hook.destroyed, state.context, [])
  release?.()
  await pending
  assert.deepEqual(state.counts(), { mounts: 0, unmounts: 0 })
  assert.equal(state.boundary.dataset.wotexIslandState, "destroyed")
})

test("an invalid initial snapshot stays failed without allocating a component", async () => {
  const state = fixture()
  state.context.el.dataset.wotexIslandSnapshot = "invalid"
  const hook = createIslandHook(state.runtime)
  await Reflect.apply(hook.mounted, state.context, [])
  assert.equal(state.boundary.dataset.wotexIslandState, "failed")
  assert.equal(state.counts().mounts, 0)
  assert.equal(state.handlers.size, 0)
  await Reflect.apply(hook.destroyed, state.context, [])
})

test("concurrent initial snapshots share one mounted component", async () => {
  const state = fixture()
  state.context.el.dataset.wotexIslandSnapshot = ""
  let release: (() => void) | undefined
  let signalLoading: (() => void) | undefined
  let loads = 0
  const loading = new Promise<void>((resolve) => {
    signalLoading = resolve
  })
  const loaded = new Promise<void>((resolve) => {
    release = resolve
  })
  state.runtime.load = () => async () => {
    loads += 1
    if (loads === 2) {
      signalLoading?.()
    }
    await loaded
    return { default: () => undefined } as unknown as IslandModule
  }
  const hook = createIslandHook(state.runtime)
  await Reflect.apply(hook.mounted, state.context, [])
  const receive = state.handlers.get(`wotex:island:${snapshot.instance_id}:snapshot`)
  assert.ok(receive)
  const first = receive(snapshot)
  const second = receive(snapshot)
  await loading
  release?.()
  await Promise.all([first, second])
  assert.equal(state.counts().mounts, 1)
  assert.equal(state.boundary.dataset.wotexIslandState, "mounted")
  await Reflect.apply(hook.destroyed, state.context, [])
  assert.equal(state.counts().unmounts, 1)
})

const snapshotEvent = `wotex:island:${snapshot.instance_id}:snapshot`
const patchEvent = `wotex:island:${snapshot.instance_id}:patch`

test("reconnect retires an unfinished import and subscribes before accepting a new snapshot", async () => {
  const state = fixture()
  const loading = Promise.withResolvers<void>()
  const loaded = Promise.withResolvers<void>()
  const firstLoad = state.runtime.load
  state.runtime.load = () => async () => {
    loading.resolve()
    await loaded.promise
    return { default: () => undefined } as unknown as IslandModule
  }
  const hook = createIslandHook(state.runtime)
  const pending = Reflect.apply(hook.mounted, state.context, [])
  await loading.promise
  Reflect.apply(hook.disconnected, state.context, [])
  state.runtime.load = firstLoad
  Reflect.apply(hook.reconnected, state.context, [])
  loaded.resolve()
  await pending
  assert.equal(state.counts().mounts, 0)
  assert.equal(state.boundary.dataset.wotexIslandState, "loading")
  assert.equal(state.handlers.size, 2)
  assert.equal(state.events.length, 1)
  await state.handlers.get(snapshotEvent)?.({ ...snapshot, generation: "1" })
  assert.equal(state.counts().mounts, 1)
  assert.equal(state.transport().connected(), true)
  assert.equal(state.boundary.dataset.wotexIslandState, "mounted")
  await Reflect.apply(hook.destroyed, state.context, [])
})

test("loss during the first render leaves the fallback in control until resync", async () => {
  const state = fixture()
  const started = Promise.withResolvers<void>()
  const rendered = Promise.withResolvers<void>()
  state.runtime.tick = () => {
    started.resolve()
    return rendered.promise
  }
  const hook = createIslandHook(state.runtime)
  const pending = Reflect.apply(hook.mounted, state.context, [])
  await started.promise
  Reflect.apply(hook.disconnected, state.context, [])
  rendered.resolve()
  await pending
  assert.equal(state.boundary.dataset.wotexIslandState, "disconnected")
  assert.equal(state.transport().connected(), false)
  Reflect.apply(hook.reconnected, state.context, [])
  await state.handlers.get(snapshotEvent)?.(snapshot)
  assert.equal(state.boundary.dataset.wotexIslandState, "mounted")
  assert.deepEqual(state.counts(), { mounts: 1, unmounts: 0 })
  await Reflect.apply(hook.destroyed, state.context, [])
})

test("a late acceptance cannot navigate after recovery", async () => {
  const state = fixture()
  const hook = createIslandHook(state.runtime)
  const delayed = Promise.withResolvers<JsonValue>()
  const sent: string[] = []
  state.context.pushEvent = (name) => {
    sent.push(name)
    if (name.endsWith(":resync")) {
      return Promise.resolve(null)
    }
    return delayed.promise
  }
  await Reflect.apply(hook.mounted, state.context, [])
  const transport = state.transport()
  const outcome = transport.push("select", { key: "one" }).then(
    () => {
      transport.navigate("document", "/docs/start/")
      return "accepted"
    },
    () => "interrupted",
  )
  Reflect.apply(hook.disconnected, state.context, [])
  Reflect.apply(hook.reconnected, state.context, [])
  await state.handlers.get(snapshotEvent)?.(snapshot)
  assert.equal(transport.connected(), true)
  delayed.resolve({ status: "accepted" })
  assert.equal(await outcome, "interrupted")
  assert.deepEqual(state.navigation, [])
  assert.deepEqual(sent, [
    `wotex:island:${snapshot.instance_id}:event`,
    `wotex:island:${snapshot.instance_id}:resync`,
  ])
  await Reflect.apply(hook.destroyed, state.context, [])
})

test("interrupted waits settle without a reply, including failures during resync", async () => {
  const state = fixture()
  const hook = createIslandHook(state.runtime)
  const lost = Promise.withResolvers<JsonValue>()
  const resync = Promise.withResolvers<JsonValue>()
  const sent: string[] = []
  state.context.pushEvent = (name) => {
    sent.push(name)
    return name.endsWith(":resync") ? resync.promise : lost.promise
  }
  await Reflect.apply(hook.mounted, state.context, [])
  const { push } = state.transport()
  const first = assert.rejects(push("select", { key: "one" }), /interrupted/)
  const second = assert.rejects(push("select", { key: "two" }), /interrupted/)
  await state.handlers.get(snapshotEvent)?.({})
  await Promise.all([first, second])
  assert.equal(state.transport().connected(), false)
  resync.reject(new Error("lost"))
  await new Promise<void>((resolve) => setImmediate(resolve))
  assert.equal(state.boundary.dataset.wotexIslandState, "failed")
  await state.handlers.get(snapshotEvent)?.(snapshot)
  assert.equal(state.transport().connected(), true)
  const last = assert.rejects(push("select", { key: "one" }), /interrupted/)
  await Reflect.apply(hook.destroyed, state.context, [])
  await last
  assert.equal(sent.filter((name) => name.endsWith(":event")).length, 3)
  assert.equal(sent.filter((name) => name.endsWith(":resync")).length, 1)
})

test("transport failures and missing or ambiguous component replies cannot accept an event", async () => {
  const state = fixture()
  const hook = createIslandHook(state.runtime)
  await Reflect.apply(hook.mounted, state.context, [])
  const { push } = state.transport()
  state.context.pushEvent = async () => {
    throw new Error("no reply")
  }
  await assert.rejects(push("select", { key: "one" }), /no reply/)
  await assert.rejects(push("unknown", {}), /unknown island event/)
  state.context.el.dataset.wotexIslandTarget = "#example"
  await assert.rejects(push("select", { key: "one" }), /did not acknowledge/)
  const reply = { status: "accepted" }
  const ok = { status: "fulfilled", value: { reply } } as const
  const refused = { status: "rejected", reason: new Error("lost") } as const
  for (const replies of [[], [ok, ok], [refused]]) {
    state.context.pushEventTo = async () => replies
    await assert.rejects(push("select", { key: "one" }), /did not acknowledge/)
  }
  state.context.pushEventTo = async (target) => {
    assert.equal(target, "#example")
    return [ok]
  }
  assert.deepEqual(await push("select", { key: "one" }), reply)
  await Reflect.apply(hook.destroyed, state.context, [])
})

test("document navigation leaves the current LiveView session only when ready", async () => {
  const state = fixture()
  const hook = createIslandHook(state.runtime)
  await Reflect.apply(hook.mounted, state.context, [])
  const { navigate } = state.transport()

  const open = () => navigate("document", "/docs/start/")

  const refused = /must stay on the current origin/
  assert.throws(() => navigate("document", "https://elsewhere.test/"), refused)
  assert.throws(() => navigate("document", "//elsewhere.test/"), refused)
  assert.throws(() => navigate("document", "/\\elsewhere.test/"), refused)
  Reflect.apply(hook.disconnected, state.context, [])
  open()
  Reflect.apply(hook.reconnected, state.context, [])
  open()
  assert.deepEqual(state.navigation, [])
  await state.handlers.get(snapshotEvent)?.(snapshot)
  open()
  assert.deepEqual(state.navigation, ["https://workbench.test/docs/start/"])
  await Reflect.apply(hook.destroyed, state.context, [])
  open()
  assert.equal(state.navigation.length, 1)
})

test("retired handlers and in-flight validation cannot reopen a reconnected transport", async () => {
  const state = fixture()
  const hook = createIslandHook(state.runtime)
  await Reflect.apply(hook.mounted, state.context, [])
  const oldSnapshot = state.handlers.get(snapshotEvent)
  const oldPatch = state.handlers.get(patchEvent)
  assert.ok(oldSnapshot && oldPatch)
  const delayed = oldSnapshot({ ...snapshot, generation: "42" })
  Reflect.apply(hook.disconnected, state.context, [])
  state.transport().navigate("patch", "/paused")
  await oldSnapshot(snapshot)
  await oldPatch({})
  await Reflect.apply(hook.updated, state.context, [])
  assert.equal(state.boundary.dataset.wotexIslandState, "disconnected")
  assert.equal(state.events.length, 0)
  Reflect.apply(hook.reconnected, state.context, [])
  Reflect.apply(hook.reconnected, state.context, [])
  await delayed
  await oldSnapshot({ ...snapshot, generation: "43" })
  await oldPatch({})
  await state.handlers.get(patchEvent)?.({})
  state.transport().navigate("patch", "/waiting")
  assert.equal(state.boundary.dataset.wotexIslandState, "loading")
  assert.equal(state.transport().connected(), false)
  assert.deepEqual(state.navigation, [])
  assert.deepEqual(state.updates, [])
  assert.equal(state.events.length, 1)
  await state.handlers.get(snapshotEvent)?.({ ...snapshot, generation: "1" })
  assert.equal(state.transport().connected(), true)
  assert.deepEqual(state.updates, [snapshot.payload])
  state.transport().navigate("patch", "/ready")
  assert.equal(state.navigation.length, 1)
  await Reflect.apply(hook.destroyed, state.context, [])
  assert.equal(state.handlers.size, 0)
})

test("malformed full and inline updates keep the last view and share one resync", async () => {
  const state = fixture()
  const hook = createIslandHook(state.runtime)
  await Reflect.apply(hook.mounted, state.context, [])
  const receive = state.handlers.get(snapshotEvent)
  const patch = state.handlers.get(patchEvent)
  assert.ok(receive && patch)
  for (const invalid of [
    {},
    { ...snapshot, instance_id: "elsewhere" },
    { ...snapshot, payload_digest: "0".repeat(64) },
  ]) {
    await receive(invalid)
    assert.equal(state.boundary.dataset.wotexIslandState, "mounted")
    assert.equal(state.transport().connected(), false)
    await assert.rejects(state.transport().push("select", { key: "one" }), /disconnected/)
    assert.equal(state.events.length, 1)
  }
  await patch({})
  assert.deepEqual(state.updates, [])
  assert.equal(state.events.length, 1)
  assert.equal(state.events[0].name, `wotex:island:${snapshot.instance_id}:resync`)
  await receive(snapshot)
  assert.equal(state.transport().connected(), true)
  const oversized = Buffer.from(JSON.stringify(snapshot) + " ".repeat(32768)).toString("base64url")
  for (const encoded of [oversized, "invalid", "invalid"]) {
    state.context.el.dataset.wotexIslandSnapshot = encoded
    await Reflect.apply(hook.updated, state.context, [])
    assert.equal(state.events.length, 2)
    assert.deepEqual(state.updates, [snapshot.payload])
    assert.equal(state.boundary.dataset.wotexIslandState, "mounted")
  }
  await receive({ ...snapshot, revision: "1" })
  assert.equal(state.transport().connected(), true)
  await patch({})
  await patch({})
  await receive(snapshot)
  assert.equal(state.events.length, 3)
  assert.equal(state.transport().connected(), false)
  await receive({ ...snapshot, revision: "1" })
  assert.equal(state.transport().connected(), true)
  await Reflect.apply(hook.destroyed, state.context, [])
})

test("duplicate revisions do not render twice or accumulate non-removable subscriptions", async () => {
  const state = fixture()
  delete state.context.removeHandleEvent
  let subscriptions = 0
  const register = state.context.handleEvent
  state.context.handleEvent = (name, callback) => {
    subscriptions += 1
    return register(name, callback)
  }
  const hook = createIslandHook(state.runtime)
  await Reflect.apply(hook.mounted, state.context, [])
  const receive = state.handlers.get(snapshotEvent)
  assert.ok(receive)
  await receive(snapshot)
  assert.deepEqual(state.updates, [])
  for (const generation of ["1", "2", "3"]) {
    Reflect.apply(hook.disconnected, state.context, [])
    await receive(snapshot)
    Reflect.apply(hook.reconnected, state.context, [])
    const next = { ...snapshot, generation }
    await receive(next)
    await receive(next)
    assert.equal(state.transport().connected(), true)
    assert.equal(state.updates.length, Number(generation))
    assert.equal(state.events.length, Number(generation))
    assert.equal(subscriptions, 2)
  }
  await Reflect.apply(hook.destroyed, state.context, [])
  await receive({ ...snapshot, generation: "4" })
  assert.equal(state.updates.length, 3)
})

test("a valid snapshot for another declared component never mounts", async () => {
  const state = fixture()
  state.context.el.dataset.wotexIslandComponent = "chart"
  const hook = createIslandHook(state.runtime)
  await Reflect.apply(hook.mounted, state.context, [])
  assert.equal(state.boundary.dataset.wotexIslandState, "failed")
  assert.equal(state.counts().mounts, 0)
  assert.equal(state.handlers.size, 0)
  await Reflect.apply(hook.destroyed, state.context, [])
})

test("a late patch cannot modify the display or request a snapshot on a new connection", async () => {
  const state = fixture()
  const hook = createIslandHook(state.runtime)
  await Reflect.apply(hook.mounted, state.context, [])
  const receive = state.handlers.get(patchEvent)
  assert.ok(receive)
  const pending = receive(transition)
  const corrupted = receive({ ...transition, payload_digest: "0".repeat(64) })
  Reflect.apply(hook.disconnected, state.context, [])
  Reflect.apply(hook.reconnected, state.context, [])
  await Promise.all([pending, corrupted])
  await state.handlers.get(patchEvent)?.(transition)
  assert.equal(state.events.length, 1)
  assert.deepEqual(state.updates, [])
  await state.handlers.get(snapshotEvent)?.(snapshot)
  await state.handlers.get(patchEvent)?.(transition)
  await state.handlers.get(patchEvent)?.(transition)
  assert.deepEqual(state.updates, [snapshot.payload, expected])
  assert.equal(state.events.length, 1)
  await Reflect.apply(hook.destroyed, state.context, [])
})
