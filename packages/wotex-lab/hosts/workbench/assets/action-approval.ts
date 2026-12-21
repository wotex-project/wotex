import { createLiveViewHook } from "$lib/live-view-hook.ts"

interface RunFocusHook {
  el: HTMLElement
  reviewFocused?: boolean
  previousView?: string
}

const reviewSelector = "[phx-hook=WotexActionApproval]"
const backSelector = ".wl-workbench-panel-header a:not([data-canvas-close])"

// The panel survives navigation within one Run. Its old tools disappear
// before updated runs, but a later focus choice outside the view must win.
const restoreRunTool = (panel: HTMLElement, previous: string) => {
  const back = panel.querySelector<HTMLElement>(backSelector)
  if (document.activeElement !== document.body && document.activeElement !== back) {
    return
  }
  const link = [...panel.querySelectorAll<HTMLElement>("[data-run-tool]")].find(
    (tool) => tool.dataset.runTool === previous,
  )
  const body = panel.querySelector<HTMLElement>(".wl-workbench-panel-body")
  if (body) {
    body.scrollTop = 0
  }
  const target = link ?? back
  target?.focus({ preventScroll: true })
  target?.scrollIntoView({ block: "nearest", inline: "nearest" })
}

export const WotexRunFocus = createLiveViewHook<RunFocusHook>({
  beforeUpdate: (hook) => {
    const active = document.activeElement
    hook.reviewFocused = hook.el.querySelector(reviewSelector)?.contains(active)
    hook.previousView =
      hook.el.querySelector(".wl-run-context")?.contains(active) ||
      active === hook.el.querySelector(backSelector)
        ? hook.el.dataset.runView
        : undefined
  },

  updated: (hook) => {
    const previous = hook.previousView
    const restore = hook.reviewFocused
    hook.previousView = undefined
    hook.reviewFocused = false
    if (previous && previous !== hook.el.dataset.runView) {
      restoreRunTool(hook.el, previous)
    } else if (
      restore &&
      document.activeElement === document.body &&
      !hook.el.querySelector(reviewSelector)
    ) {
      hook.el.querySelector<HTMLElement>("#wl-run-status")?.focus()
    }
  },
})

interface ApprovalHook {
  el: HTMLElement
  liveSocket: { isConnected: () => boolean }
  offline?: boolean
  pending?: { action: "approve" | "cancel"; decision: string }
  onReviewPush?: (event: Event) => void
  reviewFocus?: { decision: string; type?: string }
  guardDecision?: (event: Event) => void
}

const scope = (form: HTMLElement) =>
  form.dataset.reviewId ??
  JSON.stringify(
    Array.from(form.querySelectorAll<HTMLInputElement>("input[type=hidden]"), (input) => [
      input.name,
      input.value,
    ]),
  )

const reviewMessage = (hook: ApprovalHook, offline: boolean) => {
  const pending = hook.pending
  if (!pending) {
    return hook.el.dataset.reviewId
      ? "Reconnect to cancel this Run."
      : "Reconnect to review this Action before approving or cancelling."
  }
  if (offline) {
    const name = pending.action === "approve" ? "Approval" : "Cancellation"
    return `${name} outcome unknown. Reconnect to check this Run.`
  }
  return pending.action === "approve"
    ? "Waiting for the room to confirm approval."
    : "Waiting for the room to confirm cancellation."
}

const restoreFocus = (hook: ApprovalHook, controls: HTMLFieldSetElement, notice: HTMLElement) => {
  const previous = hook.reviewFocus
  hook.reviewFocus = undefined
  if (previous && document.activeElement === notice) {
    const button = previous.type
      ? controls.querySelector<HTMLButtonElement>(`button[type=${previous.type}]:enabled`)
      : null
    const fallback = hook.el.dataset.reviewId ? "wl-run-result" : "approval-title"
    const target =
      button && previous.decision === scope(hook.el) ? button : document.getElementById(fallback)
    target?.focus()
  }
}

const syncReview = (hook: ApprovalHook) => {
  const controls = hook.el.querySelector("fieldset")
  const notice = hook.el.querySelector<HTMLElement>("[role=status]")
  if (!controls || !notice) {
    return
  }

  const offline = hook.offline || !hook.liveSocket.isConnected()
  const pending = hook.pending
  if (offline || pending) {
    notice.textContent = reviewMessage(hook, offline)
    notice.hidden = false
    const focused = document.activeElement
    if (pending && (focused === document.body || controls.contains(focused))) {
      hook.reviewFocus = { decision: pending.decision }
      notice.focus()
    } else if (focused instanceof HTMLButtonElement && controls.contains(focused)) {
      hook.reviewFocus = { decision: scope(hook.el), type: focused.type }
      notice.focus()
    }
    controls.disabled = true
    return
  }

  controls.disabled = false
  restoreFocus(hook, controls, notice)
  notice.hidden = true
}

// LiveView reports the same submission on its submitter and its form. Observe
// the form once for approval and only the clicked control for cancellation.
const observePush = (hook: ApprovalHook, event: Event) => {
  if (!(event instanceof CustomEvent) || hook.pending || hook.offline) {
    return
  }
  const { event: action, loadingComplete } = event.detail ?? {}
  const expected =
    (action === "approve" && event.target === hook.el) ||
    (action === "cancel" && event.target === hook.el.querySelector("button[type=button]"))
  if (!expected || !(loadingComplete instanceof Promise)) {
    return
  }

  const pending = { action, decision: scope(hook.el) }
  hook.pending = pending
  syncReview(hook)
  // Rejoining replaces the snapshot. An old reply must never re-enable a
  // disconnected, retired or subsequently submitted decision.
  void loadingComplete.then(() => {
    if (hook.pending === pending && !hook.offline && hook.liveSocket.isConnected()) {
      hook.pending = undefined
      syncReview(hook)
    }
  })
}

export const WotexActionApproval = createLiveViewHook<ApprovalHook>({
  mounted: (hook) => {
    hook.guardDecision = (event) => {
      if (
        hook.pending ||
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
    hook.onReviewPush = (event) => observePush(hook, event)
    hook.el.addEventListener("phx:push", hook.onReviewPush)
    syncReview(hook)
  },

  updated: syncReview,

  disconnected: (hook) => {
    hook.offline = true
    syncReview(hook)
  },

  reconnected: (hook) => {
    hook.pending = undefined
    hook.offline = false
    syncReview(hook)
  },

  destroyed: (hook) => {
    hook.pending = undefined
    if (hook.onReviewPush) {
      hook.el.removeEventListener("phx:push", hook.onReviewPush)
    }
    if (hook.guardDecision) {
      hook.el.removeEventListener("click", hook.guardDecision, true)
      hook.el.removeEventListener("submit", hook.guardDecision, true)
    }
  },
})
