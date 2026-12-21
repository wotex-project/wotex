export const layoutProfileThresholds = {
  compactUpperBound: 600,
  mediumUpperBound: 840,
} as const

export type LayoutProfile = "compact" | "medium" | "expanded"

export const layoutProfileForWidth = (width: number): LayoutProfile => {
  if (width < layoutProfileThresholds.compactUpperBound) {
    return "compact"
  }
  if (width < layoutProfileThresholds.mediumUpperBound) {
    return "medium"
  }
  return "expanded"
}

const trackLayoutProfile = (content: HTMLElement) => {
  let profile: LayoutProfile | undefined

  // LiveView may remove client-owned attributes during a canvas measurement.
  // Re-observing the same parent then would start another resize in this frame.
  const restore = () => {
    if (!profile) {
      return
    }

    const shell = content.closest<HTMLElement>(".wotex-lab")
    if (content.dataset.layoutProfile !== profile) {
      content.dataset.layoutProfile = profile
    }
    if (shell && shell.dataset.layoutProfile !== profile) {
      shell.dataset.layoutProfile = profile
    }
  }

  const observer = new ResizeObserver(([entry]) => {
    if (entry) {
      profile = layoutProfileForWidth(entry.contentRect.width)
      restore()
    }
  })

  observer.observe(content)
  return { content, restore, stop: () => observer.disconnect() }
}

export const observeLayoutProfile = (content: HTMLElement): (() => void) =>
  trackLayoutProfile(content).stop

export const observeLayoutProfileWithin = (root: ParentNode): (() => void) => {
  let current: ReturnType<typeof trackLayoutProfile> | undefined

  const bindCurrentContent = () => {
    const next = root.querySelector<HTMLElement>(".wotex-lab .wl-main")
    if (next === current?.content) {
      current.restore()
      return
    }

    current?.stop()
    current = next ? trackLayoutProfile(next) : undefined
  }

  const observer = new MutationObserver(bindCurrentContent)
  observer.observe(root, {
    childList: true,
    subtree: true,
    attributes: true,
    attributeFilter: ["data-layout-profile"],
  })
  bindCurrentContent()

  return () => {
    observer.disconnect()
    current?.stop()
  }
}

export const preserveShellFocusAcrossProfiles = (shell: HTMLElement): (() => void) => {
  let compact = shell.getBoundingClientRect().width < layoutProfileThresholds.mediumUpperBound
  let focusedToggle = false

  const recordFocus = (event: FocusEvent) => {
    const target = event.target
    if (!(target instanceof Element) || target === document.body) {
      return
    }
    focusedToggle = target.matches(".wl-topbar > .wl-icon-button")
  }

  const observer = new ResizeObserver(([entry]) => {
    if (!entry) {
      return
    }

    const nextCompact = entry.contentRect.width < layoutProfileThresholds.mediumUpperBound
    if (!compact && nextCompact && focusedToggle) {
      requestAnimationFrame(() => {
        shell.querySelector<HTMLElement>('.wl-nav-link[aria-current="page"]')?.focus({
          preventScroll: true,
        })
      })
      focusedToggle = false
    }
    compact = nextCompact
  })

  shell.addEventListener("focusin", recordFocus)
  observer.observe(shell)

  return () => {
    shell.removeEventListener("focusin", recordFocus)
    observer.disconnect()
  }
}

export const preserveShellFocusWithin = (root: ParentNode): (() => void) => {
  let shell: HTMLElement | null = null

  const focusObserver = { stop: () => {} }

  const bindCurrentShell = () => {
    const nextShell = root.querySelector<HTMLElement>(".wotex-lab")
    if (nextShell === shell) {
      return
    }

    focusObserver.stop()
    shell = nextShell
    focusObserver.stop = shell ? preserveShellFocusAcrossProfiles(shell) : () => {}
  }

  const observer = new MutationObserver(bindCurrentShell)
  observer.observe(root, {
    childList: true,
    subtree: true,
  })

  bindCurrentShell()

  return () => {
    observer.disconnect()
    focusObserver.stop()
  }
}
