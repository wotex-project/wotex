const createBridge = (name) => {
  const delegate = Symbol("wotex-lab-storybook-hook")
  const ready = Symbol("wotex-lab-storybook-ready")
  let bridge

  const mounted = async (context) => {
    context[ready] ??= import("/contract-assets/storybook-module.js").then(() => {
      const hook = window.storybook?.Hooks?.[name]
      if (!hook || hook === bridge) {
        throw new Error("Wotex Lab Storybook hook did not load")
      }
      context[delegate] = hook
      return hook
    })
    const hook = await context[ready]
    return hook.mounted?.call(context)
  }

  const forward = (name) => async (context) => {
    const hook = await context[ready]
    return hook[name]?.call(context)
  }

  const destroyed = async (context) => {
    const hook = context[delegate] ?? (await context[ready])
    return hook.destroyed?.call(context)
  }

  const callbacks = {
    mounted,
    updated: forward("updated"),
    disconnected: forward("disconnected"),
    reconnected: forward("reconnected"),
    destroyed,
  }
  bridge = Object.fromEntries(
    Object.entries(callbacks).map(([name, callback]) => [
      name,
      new Proxy(callback, { apply: (handler, context) => handler(context) }),
    ]),
  )
  return bridge
}

const register = () => {
  const storybook = window.storybook ?? {}
  window.storybook = {
    ...storybook,
    Hooks: {
      ...storybook.Hooks,
      WotexLabSvelteIsland: createBridge("WotexLabSvelteIsland"),
      WotexLabStoryProfile: createBridge("WotexLabStoryProfile"),
    },
  }
}

register()

// The development manager owns these controls. Keep the pinned manager's
// markup and event handlers in place when LiveView patches the page.
const connectManager = (doc) => {
  const find = (selector) => doc.querySelector(selector)

  const set = (element, attributes) => {
    if (!element) {
      return
    }
    for (const [name, value] of Object.entries(attributes)) {
      if (element.getAttribute(name) !== value) {
        element.setAttribute(name, value)
      }
    }
  }

  set(find("meta[name=viewport]"), { content: "width=device-width, initial-scale=1" })

  const opener = "#psb-breadcrumb-icon [phx-click]"
  const closer = "#psb-close-sidebar-icon [phx-click]"

  const action = (selector, label) => {
    const control = find(selector)
    control?.removeAttribute("aria-hidden")
    set(control, { role: "button", tabindex: "0", "aria-label": label })
  }

  const landmarks = () => {
    set(find("#psb-live-container"), { role: "main" })
    set(find("#psb-sidebar-container"), { role: "complementary", "aria-label": "Catalogue" })
    set(find("#psb-sidebar nav"), { "aria-label": "Stories" })
    set(find("#psb-main > header nav"), { "aria-label": "Breadcrumbs" })
    set(find("#psb-story-live > div:first-child h2"), { role: "heading", "aria-level": "1" })
    set(find("#psb-story-live > div:first-child nav"), { "aria-label": "Story view" })
    set(find("#psb-story-live select[id$='-navigation-form_tab']"), { "aria-label": "Story view" })
    set(find("#psb-search-button"), { "aria-label": "Quick search" })
    set(find("#psb-theme-dropdown")?.closest("button"), { "aria-label": "Choose a theme" })
    set(find("#psb-colormode-dropdown")?.closest("button"), { "aria-label": "Choose a color mode" })
    action(opener, "Open stories")
    action(closer, "Close stories")
  }

  let active = false

  const syncSidebar = () => {
    const main = find("#psb-main")
    const open = find(opener)
    const close = find(closer)
    if (!main || !open || !close) {
      return
    }

    const visible = close.getClientRects().length > 0
    set(open, { "aria-expanded": String(visible), "aria-controls": "psb-sidebar-container" })
    if (main.inert !== visible) {
      main.inert = visible
    }
    if (active !== visible) {
      active = visible
      if (visible) {
        close.focus()
      } else if (open.getClientRects().length > 0) {
        open.focus()
      }
    }
  }

  const mount = () => {
    landmarks()
    const sidebar = find("#psb-sidebar-container")
    if (!sidebar) {
      return
    }
    const changes = new MutationObserver(syncSidebar)
    changes.observe(sidebar, { attributes: true, attributeFilter: ["class"] })
    window.addEventListener("resize", syncSidebar)
    doc.addEventListener("phx:update", () => {
      landmarks()
      syncSidebar()
    })
    doc.addEventListener("keydown", (event) => {
      if (
        event.defaultPrevented ||
        event.repeat ||
        event.isComposing ||
        event.altKey ||
        event.ctrlKey ||
        event.metaKey
      ) {
        return
      }
      if (event.key === "Escape" && active) {
        event.preventDefault()
        find(closer)?.click()
      } else if (
        ["Enter", " "].includes(event.key) &&
        [find(opener), find(closer)].includes(event.target)
      ) {
        event.preventDefault()
        event.target.click()
      }
    })
    syncSidebar()
  }

  if (doc.readyState === "loading") {
    doc.addEventListener("DOMContentLoaded", mount, { once: true })
  } else {
    mount()
  }
}

if (window.document) {
  connectManager(window.document)
}
