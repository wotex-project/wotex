type Control = HTMLElement | SVGElement

type Origin = {
  control: Control
  key?: string
}

// Focus belongs to a single island. Never reclaim it after the user has left.
export const createIslandFocus = (root: HTMLElement, boundary: HTMLElement) => {
  let pending: Origin | undefined
  let restoring = false

  const capture = (): Origin | undefined => {
    const control = root.ownerDocument?.activeElement
    if (
      !control ||
      !root.contains(control) ||
      !(control instanceof HTMLElement || control instanceof SVGElement)
    ) {
      return undefined
    }
    return { control, key: control.dataset.wotexFocusKey }
  }

  const park = () => {
    const origin = capture()
    if (origin) {
      pending = origin
      boundary.focus({ preventScroll: true })
    }
  }

  const destination = ({ control, key }: Origin) => {
    if (root.contains(control) && control.dataset.wotexFocusKey === key) {
      return control
    }
    if (key === undefined) {
      return boundary
    }
    const matches = Array.from(root.querySelectorAll<Control>("[data-wotex-focus-key]")).filter(
      (candidate) => candidate.dataset.wotexFocusKey === key,
    )
    return matches.length === 1 ? matches[0] : boundary
  }

  const restore = (previous?: Origin) => {
    const origin = pending ?? previous
    const parked = Boolean(pending)
    pending = undefined
    if (!origin) {
      return
    }
    const { activeElement, body } = root.ownerDocument
    if (
      parked
        ? activeElement !== boundary
        : activeElement !== body && activeElement !== origin.control
    ) {
      return
    }
    const target = destination(origin)
    if (activeElement === target && !target.matches(":disabled")) {
      return
    }
    restoring = true
    try {
      target.focus({ preventScroll: true })
      if (root.ownerDocument.activeElement !== target) {
        boundary.focus({ preventScroll: true })
      }
    } finally {
      restoring = false
    }
  }

  return { capture, park, restore, restoring: () => restoring }
}
