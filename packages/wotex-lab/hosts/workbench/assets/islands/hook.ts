import { mount, tick, unmount } from "svelte"
import { decodeBase64Url } from "$lib/islands/canonical.ts"
import { createIslandFocus } from "$lib/islands/focus.ts"
import {
  buildEvent,
  createIslandState,
  limits,
  validateFullSnapshot,
} from "$lib/islands/protocol.ts"
import { islandLoader } from "$lib/islands/registry.ts"
import type {
  FullSnapshot,
  IslandInstance,
  IslandLoader,
  IslandTransport,
  JsonValue,
} from "$lib/islands/types.ts"
import { createLiveViewHook } from "$lib/live-view-hook.ts"

export interface IslandHookContext {
  el: HTMLElement
  pushEvent: (event: string, payload: unknown) => Promise<JsonValue>
  pushEventTo?: (
    target: string,
    event: string,
    payload: unknown,
  ) => Promise<PromiseSettledResult<{ reply: JsonValue }>[]>
  handleEvent: (event: string, callback: (payload: unknown) => void) => unknown
  removeHandleEvent?: (reference: unknown) => void
  liveSocket?: {
    execJS?: (element: Element, command: string) => void
  }
}

export interface IslandRuntime {
  load: (name: string) => IslandLoader | undefined
  mount: typeof mount
  unmount: typeof unmount
  tick: typeof tick
}

const defaultRuntime: IslandRuntime = {
  load: islandLoader,
  mount,
  unmount,
  tick,
}

export const createIslandHook = (runtime: IslandRuntime = defaultRuntime) => {
  const controllers = new WeakMap<IslandHookContext, IslandController>()

  return createLiveViewHook<IslandHookContext>({
    mounted: async (hook) => {
      const existing = controllers.get(hook)
      if (existing) {
        await existing.refresh()
        return
      }
      const controller = createIslandController(hook, runtime)
      controllers.set(hook, controller)
      await controller.start()
    },

    updated: async (hook) => {
      await controllers.get(hook)?.refresh()
    },

    disconnected: (hook) => {
      controllers.get(hook)?.connection(false)
    },

    reconnected: (hook) => {
      controllers.get(hook)?.connection(true)
    },

    destroyed: async (hook) => {
      await controllers.get(hook)?.destroy()
      controllers.delete(hook)
    },
  })
}

type IslandController = ReturnType<typeof createIslandController>

const createIslandController = (hook: IslandHookContext, runtime: IslandRuntime) => {
  const mountRoot = hook.el
  const boundary = hook.el.closest<HTMLElement>("[data-wotex-island]")

  if (!boundary) {
    throw new Error("island mount is outside its boundary")
  }

  const focus = createIslandFocus(mountRoot, boundary)
  let instance: IslandInstance | undefined
  let state: ReturnType<typeof createIslandState> | undefined
  let connected = true
  let ready = false
  let destroyed = false
  let resyncPending: Promise<JsonValue> | undefined
  const pending = new Set<(reason: Error) => void>()
  let epoch = 0
  let eventReferences: unknown[] = []
  let lastInline = ""

  const current = (session: number) => !destroyed && connected && session === epoch

  const canSend = () => connected && ready && !destroyed && !focus.restoring()

  const inlineSnapshot = (encoded: string) => {
    if (Math.floor((encoded.length * 3) / 4) > limits.inlineSnapshotBytes) {
      throw new Error("inline island snapshot is too large")
    }
    return decodeBase64Url(encoded)
  }

  const start = async () => {
    const session = epoch
    boundary.dataset.wotexIslandState = "loading"
    try {
      const encoded = mountRoot.dataset.wotexIslandSnapshot
      if (encoded) {
        lastInline = encoded
        await mountSnapshot(inlineSnapshot(encoded), session)
      } else {
        subscribe()
        requestResync(session)
      }
    } catch {
      if (current(session)) {
        boundary.dataset.wotexIslandState = "failed"
      }
    }
  }

  const refresh = async () => {
    if (!connected) {
      return
    }
    const encoded = mountRoot.dataset.wotexIslandSnapshot
    if (encoded && encoded !== lastInline) {
      lastInline = encoded
      try {
        await receiveFull(inlineSnapshot(encoded), epoch)
      } catch {
        rejectUpdate(epoch)
      }
    }
  }

  const unsubscribe = () => {
    if (hook.removeHandleEvent) {
      for (const reference of eventReferences) {
        hook.removeHandleEvent(reference)
      }
      eventReferences = []
    }
  }

  // Retire only the browser's wait. A command may already have reached the server.
  const interruptReplies = () => {
    for (const reject of pending) {
      reject(new Error("island reply interrupted"))
    }
    pending.clear()
  }

  const connection = (nextConnected: boolean) => {
    if (destroyed || nextConnected === connected) {
      return
    }
    connected = nextConnected
    ready = false
    resyncPending = undefined
    if (!connected) {
      epoch++
      interruptReplies()
      unsubscribe()
      // A validation awaiting its digest may still finish. Retire its mutable
      // state along with its callbacks, retaining only the last accepted view.
      if (state) {
        state = sessionState(state.snapshot(), epoch)
      }
      focus.park()
      instance?.setConnected?.(false)
      boundary.dataset.wotexIslandState = "disconnected"
    } else {
      boundary.dataset.wotexIslandState = "loading"
      subscribe()
      requestResync(epoch)
    }
  }

  const destroy = async () => {
    if (destroyed) {
      return
    }
    destroyed = true
    connected = false
    ready = false
    interruptReplies()
    unsubscribe()
    if (instance) {
      await runtime.unmount(instance)
    }
    instance = undefined
    boundary.dataset.wotexIslandState = "destroyed"
  }

  const subscribe = () => {
    const instanceId = mountRoot.dataset.wotexIslandInstance
    if (!instanceId || eventReferences.length > 0) {
      return
    }
    const session = epoch

    // A runtime without removal keeps one subscription for the hook lifetime.
    const source = () => (hook.removeHandleEvent ? session : epoch)

    eventReferences.push(
      hook.handleEvent(`wotex:island:${instanceId}:snapshot`, (value) =>
        receiveFull(value, source()),
      ),
      hook.handleEvent(`wotex:island:${instanceId}:patch`, (value) =>
        receivePatch(value, source()),
      ),
    )
  }

  const requestResync = (session: number) => {
    const instanceId = mountRoot.dataset.wotexIslandInstance
    if (!current(session) || !instanceId || resyncPending) {
      return
    }
    if (ready) {
      interruptReplies()
      focus.park()
      ready = false
      instance?.setConnected?.(false)
    }
    const request = pushHookEvent(`wotex:island:${instanceId}:resync`, {})
    resyncPending = request
    void request.catch(() => {
      if (current(session) && resyncPending === request) {
        resyncPending = undefined
        boundary.dataset.wotexIslandState = "failed"
      }
    })
  }

  const rejectUpdate = (session: number) => {
    if (!current(session)) {
      return
    }
    if (!instance) {
      boundary.dataset.wotexIslandState = "rejected"
    }
    requestResync(session)
  }

  const sessionState = (snapshot: FullSnapshot, session: number) =>
    createIslandState(snapshot, () => requestResync(session))

  const mounted = async (session: number, previous?: ReturnType<typeof focus.capture>) => {
    await runtime.tick()
    if (current(session) && ready) {
      boundary.dataset.wotexIslandState = "mounted"
      focus.restore(previous)
    }
  }

  const mountSnapshot = async (value: unknown, session: number) => {
    const snapshot = await validateFullSnapshot(value)
    if (!current(session)) {
      return
    }
    if (snapshot.instance_id !== mountRoot.dataset.wotexIslandInstance) {
      throw new Error("wrong island instance")
    }
    const expected = mountRoot.dataset.wotexIslandComponent
    if (expected && snapshot.component !== expected) {
      throw new Error("wrong island component")
    }
    const loader = runtime.load(snapshot.component)
    if (!loader) {
      throw new Error("unregistered island component")
    }
    const module = await loader()
    if (!current(session)) {
      return
    }
    if (state) {
      await replaceSnapshot(snapshot, session)
      return
    }
    const transport: IslandTransport = {
      connected: canSend,

      navigate: (kind, href) => navigate(kind, href),

      push: (event, payload, commandId) => push(event, payload, commandId),
    }
    ready = true
    try {
      instance = runtime.mount(module.default, {
        target: mountRoot,
        props: {
          payload: snapshot.payload,
          transport,
        },
      }) as IslandInstance
    } catch (error) {
      ready = false
      throw error
    }
    state = sessionState(snapshot, session)
    resyncPending = undefined
    subscribe()
    await mounted(session)
  }

  const receiveFull = async (value: unknown, session: number) => {
    if (!current(session)) {
      return
    }
    try {
      if (!state) {
        await mountSnapshot(value, session)
      } else {
        await replaceSnapshot(value, session)
      }
    } catch {
      rejectUpdate(session)
    }
  }

  const replaceSnapshot = async (value: unknown, session: number) => {
    const previous = state?.snapshot()
    await state?.replace(value)
    if (!current(session) || !state) {
      return
    }
    const next = state.snapshot()
    if (ready && next.generation === previous?.generation && next.revision === previous.revision) {
      return
    }
    const origin = focus.capture()
    instance?.update?.(next.payload)
    resyncPending = undefined
    ready = true
    instance?.setConnected?.(true)
    await mounted(session, origin)
  }

  const receivePatch = async (value: unknown, session: number) => {
    if (!current(session) || !ready) {
      return
    }
    const result = await state?.patch(value)
    if (current(session) && ready && result === "applied" && state) {
      const origin = focus.capture()
      instance?.update?.(state.snapshot().payload)
      await mounted(session, origin)
    }
  }

  const push = async (event: string, payload: Record<string, JsonValue>, commandId?: string) => {
    if (!canSend() || !state) {
      throw new Error("island is disconnected")
    }
    const envelope = buildEvent(state.snapshot(), event, payload, commandId)
    return new Promise<JsonValue>((resolve, reject) => {
      pending.add(reject)
      void pushHookEvent(`wotex:island:${envelope.instance_id}:event`, envelope)
        .then(resolve, reject)
        .finally(() => pending.delete(reject))
    })
  }

  const pushHookEvent = async (event: string, payload: unknown) => {
    const target = mountRoot.dataset.wotexIslandTarget
    if (!target) {
      return hook.pushEvent(event, payload)
    }
    const replies = await hook.pushEventTo?.(target, event, payload)
    if (replies?.length !== 1 || replies[0]?.status !== "fulfilled") {
      throw new Error("island target did not acknowledge the event")
    }
    return replies[0].value.reply
  }

  const navigate: IslandTransport["navigate"] = (kind, href) => {
    if (!canSend()) {
      return
    }
    if (!href.startsWith("/") || href.startsWith("//")) {
      throw new Error("island navigation must stay on the current origin")
    }
    if (kind === "document") {
      const current = mountRoot.ownerDocument.location
      const destination = new URL(href, current.href)
      if (destination.origin !== current.origin) {
        throw new Error("island navigation must stay on the current origin")
      }
      current.assign(destination.href)
      return
    }

    const command = JSON.stringify([
      [
        kind,
        {
          href,
        },
      ],
    ])
    hook.liveSocket?.execJS?.(mountRoot, command)
  }

  return { start, refresh, connection, destroy }
}

export const WotexLabSvelteIsland = createIslandHook()
