import { manageSubmitFocus } from "$lib/form-focus.ts"
import { createLiveViewHook } from "$lib/live-view-hook.ts"

interface PropertyRead {
  el: HTMLFormElement
  handleEvent: (event: string, callback: (payload: unknown) => void) => unknown
  removeHandleEvent: (reference: unknown) => void
  listener?: unknown
  focus?: ReturnType<typeof manageSubmitFocus>
  timer?: number
  onSubmit?: () => void
}

const clearNotice = (hook: PropertyRead) => {
  window.clearTimeout(hook.timer)
  hook.timer = undefined
  const notice = hook.el.querySelector("[role=status]")
  if (notice) {
    notice.textContent = ""
  }
}

const announceRead = (hook: PropertyRead, payload: unknown) => {
  clearNotice(hook)
  if (typeof payload !== "object" || !payload || !("message" in payload)) {
    return
  }
  const { message } = payload
  if (typeof message !== "string") {
    return
  }

  // Wait for the submitter to regain focus and for the visible receipt
  // to settle. The same result must still be audible on a second read.
  hook.timer = window.setTimeout(() => {
    hook.timer = undefined
    const notice = hook.el.querySelector("[role=status]")
    if (notice) {
      notice.textContent = message
    }
  }, 300)
}

export const WotexPropertyRead = createLiveViewHook<PropertyRead>({
  mounted: (hook) => {
    hook.onSubmit = () => clearNotice(hook)
    hook.el.addEventListener("submit", hook.onSubmit)
    hook.focus = manageSubmitFocus(hook.el, "read", () => hook.el.querySelector("button"))
    hook.listener = hook.handleEvent(`wotex:property-read:${hook.el.id}`, (payload) =>
      announceRead(hook, payload),
    )
  },

  disconnected: (hook) => {
    hook.focus?.cancel()
    clearNotice(hook)
  },

  destroyed: (hook) => {
    clearNotice(hook)
    if (hook.onSubmit) {
      hook.el.removeEventListener("submit", hook.onSubmit)
    }
    hook.focus?.destroy()
    hook.removeHandleEvent(hook.listener)
  },
})
