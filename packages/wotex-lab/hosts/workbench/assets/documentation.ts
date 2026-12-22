import { mountResultOptions } from "$lib/documentation-search.ts"
import { mountTables } from "$lib/documentation-table.ts"

const catalogueStatus = (query: string, count: number) => {
  if (!query) {
    return ""
  }
  if (count === 0) {
    return "No matches"
  }
  return `${count} ${count === 1 ? "match" : "matches"}`
}

const requestedCatalogue = (hash: string) => {
  if (hash === "#doc-api") {
    return "api"
  }
  if (hash === "#doc-packages") {
    return "packages"
  }
  return "article"
}

const updateNavigation = (root: HTMLElement, view: string) => {
  const section = view === "article" ? (root.dataset.docSection ?? "guides") : view
  for (const link of root.querySelectorAll<HTMLAnchorElement>(
    ".doc-primary-nav a, .doc-drawer-sections a",
  )) {
    const selected = section === "guides" ? !link.hash : link.hash === `#doc-${section}`
    if (selected) {
      link.setAttribute("aria-current", "page")
    } else {
      link.removeAttribute("aria-current")
    }
  }
}

const filterCatalogue = (catalogue: HTMLElement, query: string) => {
  let count = 0
  for (const item of catalogue.querySelectorAll<HTMLElement>("[data-doc-catalogue-item]")) {
    item.hidden = !(item.textContent ?? "").toLocaleLowerCase().includes(query)
    if (!item.hidden) {
      count++
    }
  }
  for (const group of catalogue.querySelectorAll<HTMLElement>("[data-doc-catalogue-group]")) {
    group.hidden = !group.querySelector("[data-doc-catalogue-item]:not([hidden])")
  }
  const status = catalogue.querySelector<HTMLElement>("[data-doc-catalogue-status]")
  if (status) {
    status.textContent = catalogueStatus(query, count)
  }
}

// A section may move between the header and the closed drawer while the
// reader is searching or browsing a catalogue. Keep its original identity.
const visibleOrigin = (root: HTMLElement, source: HTMLElement | null) => {
  if (!source) {
    return null
  }
  if (source.getClientRects().length) {
    return source
  }
  if (source.matches("[data-doc-nav-toggle]")) {
    return (
      root.querySelector<HTMLAnchorElement>(".doc-primary-nav a[aria-current]") ??
      root.querySelector<HTMLAnchorElement>(".doc-primary-nav a")
    )
  }
  if (source.closest(".doc-primary-nav, [data-doc-nav]")) {
    const menu = root.querySelector<HTMLElement>("[data-doc-nav-toggle]")
    if (menu?.getClientRects().length) {
      return menu
    }
    if (!source.closest(".doc-drawer-sections")) {
      return null
    }
    for (const link of root.querySelectorAll<HTMLAnchorElement>(".doc-primary-nav a")) {
      if (link.dataset.docIndex === source.dataset.docIndex && link.getClientRects().length) {
        return link
      }
    }
  }
  return null
}

// WebKit can coalesce a pair of media query changes while still moving
// focus into the narrow layout. Check the rendered controls on resize.
const followNavigation = (
  root: HTMLElement,
  menu: HTMLButtonElement,
  dismiss: () => void,
  signal: AbortSignal,
) => {
  let displaced: HTMLElement | null = null
  let railSource: HTMLElement | null = null

  root.addEventListener(
    "focusout",
    (event) => {
      // Some browsers blur a hidden control before dispatching resize.
      const target = event.target
      displaced =
        !event.relatedTarget && target instanceof HTMLElement && !target.getClientRects().length
          ? target
          : null
      if (target === menu && !displaced) {
        railSource = null
      }
    },
    { signal },
  )

  window.addEventListener(
    "resize",
    () => {
      const active = document.activeElement === document.body ? displaced : document.activeElement
      displaced = null
      const wide = !menu.getClientRects().length
      if (wide) {
        dismiss()
      }
      if (
        !(active instanceof HTMLElement) ||
        !root.contains(active) ||
        active.getClientRects().length
      ) {
        return
      }
      if (!wide && active.closest(".doc-primary-nav, [data-doc-nav]")) {
        railSource = active
        menu.focus({ preventScroll: true })
      } else if (wide && (active === menu || active.closest(".doc-drawer-sections"))) {
        const previous = active === menu && railSource ? railSource : active
        visibleOrigin(root, previous)?.focus()
      }
    },
    { signal },
  )
}

// Phoenix Assets owns the search and navigation state. The compact reader
// restores the keyboard origin when its inline panels replace one another.
const mountReaderFocus = (root: HTMLElement, signal: AbortSignal) => {
  const menu = root.querySelector<HTMLButtonElement>("[data-doc-nav-toggle]")
  const drawer = root.querySelector<HTMLElement>("[data-doc-nav]")
  const search = root.querySelector<HTMLElement>("[data-doc-search-dialog]")
  const trigger = root.querySelector<HTMLButtonElement>("[data-doc-search-open]")
  let source: HTMLElement | null = null

  if (menu && drawer) {
    const expanded = () => menu.getAttribute("aria-expanded") === "true"

    let pending: number | null = null

    const cancelEntry = () => {
      if (pending !== null) {
        window.clearTimeout(pending)
        pending = null
      }
    }

    const enter = () => {
      cancelEntry()
      drawer.querySelector<HTMLAnchorElement>(".doc-drawer-sections a")?.focus()
    }

    // Let the accessibility tree report expansion before focus moves.
    // Otherwise Orca can send focus back to the button after reading the link.
    const menuObserver = new MutationObserver(() => {
      cancelEntry()
      if (expanded()) {
        const origin = document.activeElement
        pending = window.setTimeout(() => {
          pending = null
          if (expanded() && document.activeElement === origin) {
            enter()
          }
        }, 150)
      }
    })
    menu.addEventListener(
      "keydown",
      (event) => {
        if (event.key === "Tab" && !event.shiftKey && pending !== null && expanded()) {
          // A fast Tab should advance from the first link even during the delay.
          enter()
        }
      },
      { signal },
    )
    signal.addEventListener("abort", cancelEntry, { once: true })
    menuObserver.observe(menu, { attributes: true, attributeFilter: ["aria-expanded"] })
    signal.addEventListener("abort", () => menuObserver.disconnect(), { once: true })

    const dismiss = () => {
      if (expanded()) {
        menu.click()
      }
    }

    document.addEventListener(
      "focusin",
      (event) => {
        if (
          event.target instanceof Node &&
          event.target !== menu &&
          !drawer.contains(event.target)
        ) {
          dismiss()
        }
      },
      { signal },
    )
    followNavigation(root, menu, dismiss, signal)
  }

  if (!search || !trigger) {
    return
  }
  search.id = search.id || "doc-reader-search"
  trigger.setAttribute("aria-controls", search.id)
  trigger.setAttribute("aria-expanded", String(search.hasAttribute("open")))

  document.addEventListener(
    "keydown",
    (event) => {
      if (
        (event.ctrlKey || event.metaKey) &&
        event.key.toLowerCase() === "k" &&
        !search.hasAttribute("open")
      ) {
        const active = document.activeElement
        if (active instanceof HTMLElement && root.contains(active)) {
          source = active
        }
      }
    },
    { capture: true, signal },
  )

  const searchObserver = new MutationObserver(() => {
    const open = search.hasAttribute("open")
    trigger.setAttribute("aria-expanded", String(open))
    if (!open) {
      // An index jump or a result activation may already own the new focus.
      if (document.activeElement === trigger) {
        visibleOrigin(root, source)?.focus({ preventScroll: true })
      }
      source = null
    }
  })
  searchObserver.observe(search, { attributes: true, attributeFilter: ["open"] })
  signal.addEventListener("abort", () => searchObserver.disconnect(), { once: true })
}

const mountReader = () => {
  const root = document.querySelector<HTMLElement>(".lab-docs")
  if (!root) {
    return
  }
  // Keep the native disclosure if the shared navigation module did not start.
  const navigation = root.querySelector<HTMLDetailsElement>(".doc-native-navigation")
  if (navigation) {
    if (!navigation.closest("[data-doc-nav-state]")) {
      return
    }
    navigation.open = true
  }
  const abort = new AbortController()
  mountReaderFocus(root, abort.signal)
  mountResultOptions(root, abort.signal)
  mountTables(root, abort.signal)
  let catalogueSource: HTMLElement | null = null

  const theme = () => {
    const value = document.documentElement.dataset.docTheme ?? root.dataset.docTheme ?? "system"
    root.dataset.wotexTheme = value
    for (const button of root.querySelectorAll<HTMLElement>("[data-doc-theme-value]")) {
      button.setAttribute("aria-pressed", String(button.dataset.docThemeValue === value))
    }
  }

  const observer = new MutationObserver(theme)
  observer.observe(root, {
    attributes: true,
    attributeFilter: ["data-doc-theme"],
  })
  observer.observe(document.documentElement, {
    attributes: true,
    attributeFilter: ["data-doc-theme"],
  })
  theme()

  const catalogueView = () => {
    const previous = root.dataset.docView
    const requested = requestedCatalogue(location.hash)
    const view =
      requested !== "article" && root.querySelector(`[data-doc-catalogue="${requested}"]`)
        ? requested
        : "article"
    root.dataset.docView = view
    for (const catalogue of root.querySelectorAll<HTMLDetailsElement>("[data-doc-catalogue]")) {
      catalogue.open = catalogue.dataset.docCatalogue === view
      if (catalogue.open) {
        catalogue.querySelector<HTMLElement>("h1")?.focus({
          preventScroll: true,
        })
      }
    }
    updateNavigation(root, view)
    if (previous && previous !== "article" && view === "article" && !location.hash) {
      const fallback = root.querySelector<HTMLElement>("#doc-main")
      const target = visibleOrigin(root, catalogueSource) ?? fallback
      target?.focus({ preventScroll: true })
    }
  }

  catalogueView()

  window.addEventListener("hashchange", catalogueView, {
    signal: abort.signal,
  })

  root.addEventListener(
    "input",
    (event) => {
      if (
        !(event.target instanceof HTMLInputElement) ||
        !event.target.hasAttribute("data-doc-catalogue-filter")
      ) {
        return
      }
      const catalogue = event.target.closest<HTMLElement>("[data-doc-catalogue]")
      if (!catalogue) {
        return
      }
      const query = event.target.value.trim().toLocaleLowerCase()
      filterCatalogue(catalogue, query)
    },
    {
      signal: abort.signal,
    },
  )

  const copyIcon = root.dataset.docCopyIcon
  if (copyIcon) {
    for (const button of root.querySelectorAll<HTMLButtonElement>("[data-doc-copy]")) {
      const icon = document.createElement("img")
      icon.src = copyIcon
      icon.alt = ""
      button.setAttribute("aria-label", "Copy code")
      button.replaceChildren(icon)
    }
  }

  root.addEventListener(
    "click",
    (event) => {
      if (!(event.target instanceof Element)) {
        return
      }
      const index = event.target.closest<HTMLAnchorElement>("[data-doc-index]")
      if (index) {
        catalogueSource = index
        root
          .querySelector<HTMLButtonElement>(
            "[data-doc-search-dialog][open] [data-doc-search-close]",
          )
          ?.click()
        root
          .querySelector<HTMLButtonElement>('[data-doc-nav-toggle][aria-expanded="true"]')
          ?.click()
        if (location.pathname === index.pathname && location.hash === index.hash) {
          catalogueView()
        }
        return
      }
      const scope = event.target.closest<HTMLButtonElement>("[data-doc-search-scope]")
      if (!scope) {
        return
      }
      const select = root.querySelector<HTMLSelectElement>('[data-doc-search-filter="tag"]')
      if (!select) {
        return
      }
      select.value = scope.dataset.docSearchScope ?? ""
      select.dispatchEvent(
        new Event("change", {
          bubbles: true,
        }),
      )
    },
    {
      signal: abort.signal,
    },
  )

  root.addEventListener(
    "change",
    (event) => {
      if (
        !(event.target instanceof HTMLSelectElement) ||
        event.target.dataset.docSearchFilter !== "tag"
      ) {
        return
      }
      const value = event.target.value
      for (const scope of root.querySelectorAll<HTMLButtonElement>("[data-doc-search-scope]")) {
        scope.setAttribute("aria-pressed", String(scope.dataset.docSearchScope === value))
      }
    },
    {
      signal: abort.signal,
    },
  )

  document.addEventListener(
    "keydown",
    (event) => {
      if (event.key !== "Escape") {
        return
      }
      for (const trigger of root.querySelectorAll<HTMLElement>(
        '[data-doc-nav-toggle][aria-expanded="true"]',
      )) {
        trigger.click()
        trigger.focus()
      }
    },
    {
      signal: abort.signal,
    },
  )

  window.addEventListener(
    "pagehide",
    (event) => {
      if (!event.persisted) {
        abort.abort()
        observer.disconnect()
      }
    },
    {
      signal: abort.signal,
    },
  )
}

if (document.readyState === "loading") {
  document.addEventListener("DOMContentLoaded", mountReader, {
    once: true,
  })
} else {
  mountReader()
}
