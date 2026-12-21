import { manageSubmitFocus } from "$lib/form-focus.ts"
import { createLiveViewHook } from "$lib/live-view-hook.ts"

interface Registration {
  el: HTMLFormElement
  draft?: { field: HTMLTextAreaElement; value: string; start: number; end: number }
  focus?: ReturnType<typeof manageSubmitFocus>
}

const revealControl = (event: FocusEvent) => {
  if (event.target instanceof HTMLElement) {
    event.target.scrollIntoView({ block: "nearest", inline: "nearest" })
  }
}

export const WotexThingRegistration = createLiveViewHook<Registration>({
  mounted: (hook) => {
    hook.el.addEventListener("focusin", revealControl)
    hook.focus = manageSubmitFocus(
      hook.el,
      "register_td",
      () =>
        hook.el.querySelector<HTMLElement>("#registration-result") ??
        hook.el.querySelector("textarea"),
    )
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
    hook.focus?.cancel()
  },

  destroyed: (hook) => {
    hook.el.removeEventListener("focusin", revealControl)
    hook.focus?.destroy()
    hook.draft = undefined
  },
})
