import { createLiveViewHook } from "$lib/live-view-hook.ts"

interface ApprovalHook {
  el: HTMLFormElement
  liveSocket: { isConnected: () => boolean }
  offline?: boolean
  reviewFocus?: { decision: string; type: string }
  guardDecision?: (event: Event) => void
}

const scope = (form: HTMLFormElement) =>
  JSON.stringify(
    Array.from(form.querySelectorAll<HTMLInputElement>("input[type=hidden]"), (input) => [
      input.name,
      input.value,
    ]),
  )

const syncReview = (hook: ApprovalHook) => {
  const controls = hook.el.querySelector("fieldset")
  const notice = hook.el.querySelector<HTMLElement>("[role=status]")
  if (!controls || !notice) {
    return
  }

  if (hook.offline || !hook.liveSocket.isConnected()) {
    notice.hidden = false
    const focused = document.activeElement
    if (focused instanceof HTMLButtonElement && controls.contains(focused)) {
      hook.reviewFocus = { decision: scope(hook.el), type: focused.type }
      notice.focus()
    }
    controls.disabled = true
    return
  }

  controls.disabled = false
  const previous = hook.reviewFocus
  hook.reviewFocus = undefined
  if (previous && document.activeElement === notice) {
    const button = controls.querySelector<HTMLButtonElement>(
      `button[type=${previous.type}]:enabled`,
    )
    const target =
      button && previous.decision === scope(hook.el)
        ? button
        : document.getElementById("approval-title")
    target?.focus()
  }
  notice.hidden = true
}

export const WotexActionApproval = createLiveViewHook<ApprovalHook>({
  mounted: (hook) => {
    hook.guardDecision = (event) => {
      if (
        hook.offline ||
        !hook.liveSocket.isConnected() ||
        (event.type === "submit" && !hook.el.querySelector("button[type=submit]:enabled"))
      ) {
        event.preventDefault()
        event.stopImmediatePropagation()
      }
    }
    hook.el.addEventListener("click", hook.guardDecision, true)
    hook.el.addEventListener("submit", hook.guardDecision, true)
    syncReview(hook)
  },

  updated: syncReview,

  disconnected: (hook) => {
    hook.offline = true
    syncReview(hook)
  },

  reconnected: (hook) => {
    hook.offline = false
    syncReview(hook)
  },

  destroyed: (hook) => {
    if (hook.guardDecision) {
      hook.el.removeEventListener("click", hook.guardDecision, true)
      hook.el.removeEventListener("submit", hook.guardDecision, true)
    }
  },
})
