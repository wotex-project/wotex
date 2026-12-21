import { createLiveViewHook } from "$lib/live-view-hook.ts"
import "$lib/islands/design-system.css"
import { WotexActionApproval, WotexRunFocus } from "$lib/action-approval.ts"
import { WotexRoomNotice } from "$lib/board-notice.ts"
import { WotexDocumentationLink } from "$lib/documentation-link.ts"
import { WotexExperimentRun } from "$lib/experiment-run.ts"
import { WotexAnalysis, WotexMeasurement, WotexPropertyRead } from "$lib/form-notice.ts"
import { WotexLabSvelteIsland } from "$lib/islands/hook.ts"
import { observeLayoutProfileWithin, preserveShellFocusWithin } from "$lib/layout-profile.ts"
import { WotexPinNotice } from "$lib/pin-notice.ts"
import { WotexThingRegistration } from "$lib/thing-registration.ts"

interface PhoenixSocketConstructor {
  new (path: string, options?: Record<string, unknown>): unknown
}

interface LiveSocketInstance {
  connect: () => void
  disconnect: () => void
  isConnected: () => boolean
}

interface LiveSocketConstructor {
  new (
    path: string,
    socket: PhoenixSocketConstructor,
    options: Record<string, unknown>,
  ): LiveSocketInstance
}

declare global {
  interface Window {
    LiveView?: {
      LiveSocket: LiveSocketConstructor
    }
    Phoenix?: {
      Socket: PhoenixSocketConstructor
    }
    liveSocket?: LiveSocketInstance
  }
}

const csrf = document.querySelector<HTMLMetaElement>("meta[name='csrf-token']")?.content

interface BoardSearchHook {
  el: HTMLElement
  hadFocus?: boolean
  noticeTimer?: number
}

const clearBoardNotice = (hook: BoardSearchHook) => {
  window.clearTimeout(hook.noticeTimer)
  hook.noticeTimer = undefined
}

// Let the list update immediately. A screen reader can discard a live
// announcement delivered in the same burst as typing and list mutations.
const announceBoardResults = (hook: BoardSearchHook) => {
  clearBoardNotice(hook)
  const summary = hook.el.querySelector("#wl-board-search-count")?.textContent
  const notice = hook.el.querySelector("#wl-board-search-status")
  if (!summary || !notice || notice.textContent === summary) {
    return
  }
  hook.noticeTimer = window.setTimeout(() => {
    hook.noticeTimer = undefined
    const input = hook.el.querySelector<HTMLInputElement>("#wl-board-search-query")
    if (input && input.value === hook.el.dataset.resultsFor) {
      notice.textContent = summary
    }
  }, 300)
}

const focusBoardControl = (target: HTMLElement | null | undefined) => {
  target?.focus({ preventScroll: true })
  target?.scrollIntoView({ block: "nearest", inline: "nearest" })
}

const WotexBoardSearch = createLiveViewHook<BoardSearchHook>({
  mounted: (hook) => {
    const target = hook.el.dataset.focusTarget
    if (target) {
      focusBoardControl(hook.el.querySelector<HTMLElement>(target))
    }
  },

  beforeUpdate: (hook) => {
    hook.hadFocus = hook.el.contains(document.activeElement)
  },

  updated: (hook) => {
    announceBoardResults(hook)
    if (hook.hadFocus && document.activeElement === document.body) {
      focusBoardControl(hook.el.querySelector<HTMLElement>("#wl-board-search-query"))
    }
  },

  disconnected: clearBoardNotice,
  reconnected: announceBoardResults,

  destroyed: clearBoardNotice,
})

const boardSearchResultIndex = (key: string, current: number, count: number, inQuery: boolean) => {
  if (key === "Home") {
    return 0
  }
  if (key === "End") {
    return count - 1
  }
  const forward = key === "ArrowDown"
  if (inQuery) {
    return forward ? 0 : count - 1
  }
  return (current + (forward ? 1 : count - 1)) % count
}

const moveBoardSearchFocus = (event: KeyboardEvent) => {
  const target = event.target
  if (!(target instanceof HTMLElement) || !target.closest("#wl-board-search-content")) {
    return
  }
  const inQuery = target.matches("#wl-board-search-query")
  if (
    !["ArrowDown", "ArrowUp", "Home", "End"].includes(event.key) ||
    (inQuery && ["Home", "End"].includes(event.key))
  ) {
    return
  }
  const results = [
    ...document.querySelectorAll<HTMLButtonElement>("#wl-board-search-results button"),
  ]
  if (results.length === 0) {
    return
  }
  event.preventDefault()
  const current = target instanceof HTMLButtonElement ? results.indexOf(target) : -1
  const next = boardSearchResultIndex(event.key, current, results.length, inQuery)
  focusBoardControl(results[next])
}

if (document.body) {
  const stopObservingLayout = observeLayoutProfileWithin(document.body)
  const stopPreservingFocus = preserveShellFocusWithin(document.body)

  const searchKeys = (event: KeyboardEvent) => {
    if (event.defaultPrevented || event.isComposing || event.altKey) {
      return
    }
    const trigger = document.querySelector<HTMLButtonElement>(".wl-shell-canvas #wl-board-search")
    if (
      trigger &&
      !event.shiftKey &&
      (event.metaKey || event.ctrlKey) &&
      event.key.toLowerCase() === "k"
    ) {
      event.preventDefault()
      const input = document.querySelector<HTMLInputElement>("#wl-board-search-query")
      if (input) {
        focusBoardControl(input)
      } else {
        trigger.click()
      }
      return
    }
    moveBoardSearchFocus(event)
  }

  window.addEventListener("keydown", searchKeys)

  const clearBoardSearch = () => {
    const input = document.querySelector<HTMLInputElement>(
      "#wl-board-search-panel #wl-board-search-query",
    )
    if (input) {
      input.value = ""
      focusBoardControl(input)
    }
  }

  window.addEventListener("wotex:clear-board-search", clearBoardSearch)
  window.addEventListener(
    "pagehide",
    () => {
      stopObservingLayout()
      stopPreservingFocus()
      window.removeEventListener("keydown", searchKeys)
      window.removeEventListener("wotex:clear-board-search", clearBoardSearch)
    },
    {
      once: true,
    },
  )
}

if (window.Phoenix && window.LiveView && csrf) {
  const liveSocket = new window.LiveView.LiveSocket("/live", window.Phoenix.Socket, {
    hooks: {
      WotexLabSvelteIsland,
      WotexDocumentationLink,
      WotexActionApproval,
      WotexRunFocus,
      WotexExperimentRun,
      WotexPinNotice,
      WotexRoomNotice,
      WotexAnalysis,
      WotexMeasurement,
      WotexPropertyRead,
      WotexThingRegistration,
      WotexBoardSearch,
    },
    params: {
      _csrf_token: csrf,
    },
  })

  liveSocket.connect()
  window.liveSocket = liveSocket
}
