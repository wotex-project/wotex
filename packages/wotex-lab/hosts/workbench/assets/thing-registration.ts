import { createLiveViewHook } from "$lib/live-view-hook.ts"

interface Registration {
  el: HTMLFormElement
  draft?: { field: HTMLTextAreaElement; value: string; start: number; end: number }
  releaseFocus?: () => void
  onPush?: (event: Event) => void
  pending?: Promise<unknown>
}

const observePush = (hook: Registration, event: Event) => {
  if (!(event instanceof CustomEvent) || event.target !== hook.el) {
    return
  }

  const { event: action, loadingComplete } = event.detail ?? {}
  if (action !== "register_td" || !(loadingComplete instanceof Promise)) {
    return
  }

  hook.pending = loadingComplete
  void loadingComplete.then(() => {
    if (hook.pending !== loadingComplete) {
      return
    }

    hook.pending = undefined
    if (hook.el.isConnected && document.activeElement === document.body) {
      const result = hook.el.querySelector<HTMLElement>("#registration-result")
      const target = result ?? hook.el.querySelector("textarea")
      target?.focus()
    }
  })
}

export const WotexThingRegistration = createLiveViewHook<Registration>({
  mounted: (hook) => {
    // LiveView restores the submitter after a reply. Release it first so
    // someone who moves on while the request is pending keeps their focus.
    hook.releaseFocus = () => {
      const active = document.activeElement
      if (active instanceof HTMLElement && hook.el.contains(active)) {
        active.blur()
      }
    }
    hook.onPush = (event) => observePush(hook, event)
    hook.el.addEventListener("submit", hook.releaseFocus, true)
    hook.el.addEventListener("phx:push", hook.onPush)
  },

  beforeUpdate: (hook) => {
    const field = hook.el.querySelector("textarea")
    if (field) {
      // The submitted JSON never becomes a LiveView assign. Keep it only
      // across this DOM patch, including when the editor has lost focus.
      hook.draft = {
        field,
        value: field.value,
        start: field.selectionStart,
        end: field.selectionEnd,
      }
    }
  },

  updated: (hook) => {
    const draft = hook.draft
    hook.draft = undefined
    if (!draft || !hook.el.contains(draft.field)) {
      return
    }

    const { field, value, start, end } = draft
    if (field.getAttribute("aria-invalid") === "true" && !field.value) {
      field.value = value
      if (document.activeElement === field) {
        field.setSelectionRange(start, end)
      }
    }
  },

  disconnected: (hook) => {
    hook.pending = undefined
  },

  destroyed: (hook) => {
    hook.pending = undefined
    if (hook.onPush) {
      hook.el.removeEventListener("phx:push", hook.onPush)
    }
    if (hook.releaseFocus) {
      hook.el.removeEventListener("submit", hook.releaseFocus, true)
    }
    hook.draft = undefined
  },
})
