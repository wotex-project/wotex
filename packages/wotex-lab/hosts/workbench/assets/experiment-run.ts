import { createLiveViewHook } from "$lib/live-view-hook.ts"

interface RunHook {
  el: HTMLFormElement
  liveSocket: { isConnected: () => boolean }
  offline?: boolean
  pending?: Promise<unknown>
  guardRun?: (event: Event) => void
  onRunPush?: (event: Event) => void
}

const isOffline = (hook: RunHook) => hook.offline || !hook.liveSocket.isConnected()

const message = (hook: RunHook) => {
  if (!hook.pending) {
    return "Reconnect to run this experiment."
  }
  return isOffline(hook)
    ? "Run outcome unknown. Reconnect and check recent runs before trying again."
    : "Waiting for this Run to finish."
}

const syncRun = (hook: RunHook) => {
  const controls = hook.el.querySelector("fieldset")
  const notice = hook.el.querySelector<HTMLElement>("[role=status]")
  if (!controls || !notice) {
    return
  }

  if (isOffline(hook) || hook.pending) {
    notice.textContent = message(hook)
    notice.hidden = false
    if (
      controls.contains(document.activeElement) ||
      (hook.pending && document.activeElement === document.body)
    ) {
      notice.focus()
    }
    controls.disabled = true
    return
  }

  controls.disabled = false
  if (document.activeElement === notice) {
    const target = hook.el.querySelector<HTMLElement>(
      "[aria-invalid=true], button[type=submit]:enabled",
    )
    target?.focus()
  }
  notice.hidden = true
  notice.textContent = ""
}

const observeRun = (hook: RunHook, event: Event) => {
  if (!(event instanceof CustomEvent) || event.target !== hook.el || hook.pending || hook.offline) {
    return
  }
  const { event: action, loadingComplete } = event.detail ?? {}
  if (action !== "run" || !(loadingComplete instanceof Promise)) {
    return
  }

  hook.pending = loadingComplete
  syncRun(hook)
  void loadingComplete.then(() => {
    if (hook.pending === loadingComplete && !isOffline(hook)) {
      hook.pending = undefined
      syncRun(hook)
    }
  })
}

export const WotexExperimentRun = createLiveViewHook<RunHook>({
  mounted: (hook) => {
    hook.guardRun = (event) => {
      if (
        isOffline(hook) ||
        hook.pending ||
        !hook.el.querySelector("button[type=submit]:enabled")
      ) {
        event.preventDefault()
        event.stopImmediatePropagation()
      }
    }
    hook.onRunPush = (event) => observeRun(hook, event)
    hook.el.addEventListener("submit", hook.guardRun, true)
    hook.el.addEventListener("phx:push", hook.onRunPush)
    syncRun(hook)
  },

  updated: syncRun,

  disconnected: (hook) => {
    hook.offline = true
    syncRun(hook)
  },

  reconnected: (hook) => {
    hook.pending = undefined
    hook.offline = false
    syncRun(hook)
  },

  destroyed: (hook) => {
    hook.pending = undefined
    if (hook.guardRun) {
      hook.el.removeEventListener("submit", hook.guardRun, true)
    }
    if (hook.onRunPush) {
      hook.el.removeEventListener("phx:push", hook.onRunPush)
    }
  },
})
