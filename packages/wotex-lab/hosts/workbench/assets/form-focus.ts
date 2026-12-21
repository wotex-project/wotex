// LiveView remembers a form's active control and restores it on reply.
// Release it before that snapshot. Restore only if the user has not
// chosen another control and this form still owns the latest reply.
export const manageSubmitFocus = (
  form: HTMLFormElement,
  action: string,
  target: () => HTMLElement | null,
) => {
  let pending: Promise<unknown> | undefined

  const release = () => {
    const active = document.activeElement
    if (active instanceof HTMLElement && form.contains(active)) {
      active.blur()
    }
  }

  const pushed = (event: Event) => {
    if (!(event instanceof CustomEvent) || event.target !== form) {
      return
    }

    const { event: name, loadingComplete } = event.detail ?? {}
    if (name !== action || !(loadingComplete instanceof Promise)) {
      return
    }

    pending = loadingComplete
    void loadingComplete.then(() => {
      if (pending !== loadingComplete) {
        return
      }

      pending = undefined
      if (form.isConnected && document.activeElement === document.body) {
        target()?.focus()
      }
    })
  }

  const cancel = () => {
    pending = undefined
  }

  const destroy = () => {
    cancel()
    form.removeEventListener("submit", release, true)
    form.removeEventListener("phx:push", pushed)
  }

  form.addEventListener("submit", release, true)
  form.addEventListener("phx:push", pushed)
  return { cancel, destroy }
}
