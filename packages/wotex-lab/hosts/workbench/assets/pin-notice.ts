import { createLiveViewHook } from "$lib/live-view-hook.ts"

interface PinNotice {
  el: HTMLElement
  handleEvent: (event: string, callback: (payload: unknown) => void) => unknown
  removeHandleEvent: (reference: unknown) => void
  listener?: unknown
  timer?: number
}

const clearNotice = (hook: PinNotice) => {
  window.clearTimeout(hook.timer)
  hook.timer = undefined
  hook.el.textContent = ""
}

// WebKit can leave pointer focus on the main landmark through the patch.
// Keep deliberate keyboard focus, including a visit through the skip link.
const needsBoardFocus = () =>
  document.activeElement === document.body ||
  document.activeElement?.matches("#main:not(:focus-visible)")

const announcePin = (hook: PinNotice, payload: unknown) => {
  if (typeof payload !== "object" || !payload || !("kind" in payload)) {
    return
  }
  const { kind } = payload
  if (kind !== "metric" && kind !== "run") {
    return
  }

  clearNotice(hook)
  // The server sends this only after a successful pin. The panel and
  // its submitter are gone by the time LiveView delivers the event.
  if (needsBoardFocus()) {
    document
      .querySelector("[data-wotex-island='canvas'][data-wotex-island-state='mounted']")
      ?.dispatchEvent(
        new CustomEvent("wotex:restore-canvas-focus", { bubbles: true, detail: { patched: true } }),
      )
    if (needsBoardFocus()) {
      document.getElementById("wl-board-toggle")?.focus({ preventScroll: true })
    }
  }

  hook.timer = window.setTimeout(() => {
    hook.timer = undefined
    hook.el.textContent =
      kind === "metric" ? "Metric pinned to the board." : "Run result pinned to the board."
  }, 300)
}

export const WotexPinNotice = createLiveViewHook<PinNotice>({
  mounted: (hook) => {
    hook.listener = hook.handleEvent("wotex:board-pinned", (payload) => announcePin(hook, payload))
  },

  disconnected: clearNotice,

  destroyed: (hook) => {
    clearNotice(hook)
    hook.removeHandleEvent(hook.listener)
  },
})
