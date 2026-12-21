import { manageSubmitFocus } from "$lib/form-focus.ts"
import { createLiveViewHook } from "$lib/live-view-hook.ts"

interface FormNotice {
  el: HTMLFormElement
  handleEvent: (event: string, callback: (payload: unknown) => void) => unknown
  removeHandleEvent: (reference: unknown) => void
  listener?: unknown
  focus?: ReturnType<typeof manageSubmitFocus>
  timer?: number
  onSubmit?: () => void
  field?: HTMLInputElement | HTMLSelectElement
}

const clearNotice = (hook: FormNotice) => {
  window.clearTimeout(hook.timer)
  hook.timer = undefined
  const notice = hook.el.querySelector("[role=status]")
  if (notice) {
    notice.textContent = ""
  }
}

const announceResult = (hook: FormNotice, payload: unknown) => {
  clearNotice(hook)
  if (typeof payload !== "object" || !payload || !("message" in payload)) {
    return
  }
  const { message } = payload
  if (typeof message !== "string") {
    return
  }

  // Wait for the submitter to regain focus and for the visible receipt
  // to settle. Repeat submissions can have identical outcomes.
  hook.timer = window.setTimeout(() => {
    hook.timer = undefined
    const notice = hook.el.querySelector("[role=status]")
    if (notice) {
      notice.textContent = message
    }
  }, 300)
}

const formNotice = (action: string, event: (form: HTMLFormElement) => string) =>
  createLiveViewHook<FormNotice>({
    mounted: (hook) => {
      hook.onSubmit = () => {
        clearNotice(hook)
        const active = document.activeElement
        hook.field =
          (active instanceof HTMLInputElement || active instanceof HTMLSelectElement) &&
          hook.el.contains(active)
            ? active
            : undefined
      }
      hook.el.addEventListener("submit", hook.onSubmit, true)
      hook.focus = manageSubmitFocus(hook.el, action, () =>
        hook.field?.isConnected ? hook.field : hook.el.querySelector("button"),
      )
      hook.listener = hook.handleEvent(event(hook.el), (payload) => announceResult(hook, payload))
    },

    disconnected: (hook) => {
      hook.focus?.cancel()
      clearNotice(hook)
    },

    destroyed: (hook) => {
      clearNotice(hook)
      if (hook.onSubmit) {
        hook.el.removeEventListener("submit", hook.onSubmit, true)
      }
      hook.focus?.destroy()
      hook.removeHandleEvent(hook.listener)
    },
  })

export const WotexPropertyRead = formNotice("read", (form) => `wotex:property-read:${form.id}`)
export const WotexAnalysis = formNotice(
  "inspect_run",
  (form) => `wotex:analysis:${form.dataset.runId}`,
)
