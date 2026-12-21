// A list update in the same burst as typing can suppress a live announcement.
// Keep the visual count immediate and expose one settled status to readers.
const searchAnnouncement = (status: HTMLElement, input: HTMLInputElement, signal: AbortSignal) => {
  const panel = input.closest("[data-doc-search-dialog]")
  const notice = document.createElement("span")
  notice.className = "doc-search-announcement"
  notice.setAttribute("role", "status")
  notice.setAttribute("aria-atomic", "true")
  status.setAttribute("aria-hidden", "true")
  status.after(notice)

  let timer: number | undefined

  const clear = () => {
    window.clearTimeout(timer)
    timer = undefined
    notice.textContent = ""
  }

  input.addEventListener("input", clear, { signal })

  signal.addEventListener(
    "abort",
    () => {
      clear()
      notice.remove()
      status.removeAttribute("aria-hidden")
    },
    { once: true },
  )

  return (navigating: boolean) => {
    window.clearTimeout(timer)
    const text = status.textContent
    if (!text || !panel?.hasAttribute("open")) {
      clear()
      return
    }
    if (text === notice.textContent) {
      return
    }

    timer = window.setTimeout(() => {
      timer = undefined
      if (status.getClientRects().length && status.textContent === text) {
        // A new query can reuse the selected id on a different element.
        // Refresh that association once, after the last edit.
        const id = input.getAttribute("aria-activedescendant")
        if (id && !navigating && document.activeElement === input) {
          input.removeAttribute("aria-activedescendant")
          input.setAttribute("aria-activedescendant", id)
        }
        notice.textContent = text
      }
    }, 300)
  }
}

// The inline renderer supplies an option containing a link. Keep a single
// selection target with the same id and URL, controlled by the combobox.
const adoptResultLinks = (results: HTMLElement) => {
  for (const item of results.querySelectorAll<HTMLElement>(":scope > li[role=option][id]")) {
    const link = item.querySelector<HTMLAnchorElement>(":scope > a[href]")
    if (link) {
      link.setAttribute("role", "option")
      link.setAttribute("aria-selected", item.getAttribute("aria-selected") ?? "false")
      link.tabIndex = -1
      const id = item.id
      item.removeAttribute("id")
      link.id = id
      item.removeAttribute("aria-selected")
      item.setAttribute("role", "none")
    }
  }
}

export const mountResultOptions = (root: HTMLElement, signal: AbortSignal) => {
  const input = root.querySelector<HTMLInputElement>("[data-doc-search-input]")
  const status = root.querySelector<HTMLElement>("[data-doc-search-status]")
  const results = root.querySelector<HTMLElement>("[data-doc-search-results]")
  if (!results || !input || !status) {
    return
  }
  results.setAttribute("aria-label", "Search results")

  const announce = searchAnnouncement(status, input, signal)
  let navigating = false
  input.addEventListener(
    "keydown",
    (event) => {
      navigating = event.key === "ArrowUp" || event.key === "ArrowDown"
    },
    { signal },
  )

  const update = () => {
    adoptResultLinks(results)
    announce(navigating)

    // The renderer scrolls the entire row to the nearest edge. For a tall
    // excerpt this can put the title behind the sticky controls on ArrowUp.
    if (document.activeElement === input) {
      const active = results.querySelector<HTMLElement>('[aria-selected="true"]')
      if (navigating && active) {
        const top = active.getBoundingClientRect().top
        if (top < input.getBoundingClientRect().bottom || top >= window.innerHeight) {
          active.scrollIntoView({ block: "start" })
        }
      } else if (!active && status.textContent) {
        status.scrollIntoView({ block: "nearest" })
        input.scrollIntoView({ block: "nearest" })
      }
    }
    navigating = false
  }

  update()
  const observer = new MutationObserver(update)
  observer.observe(results, { childList: true })
  observer.observe(status, { childList: true })
  const panel = input.closest("[data-doc-search-dialog]")
  if (panel) {
    observer.observe(panel, { attributes: true, attributeFilter: ["open"] })
  }
  signal.addEventListener("abort", () => observer.disconnect(), { once: true })
}
