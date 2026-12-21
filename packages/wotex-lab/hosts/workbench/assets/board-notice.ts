import { createLiveViewHook } from "$lib/live-view-hook.ts"

interface BoardNotice {
  el: HTMLElement
  handleEvent: (event: string, callback: (payload: unknown) => void) => unknown
  removeHandleEvent: (reference: unknown) => void
  listeners?: unknown[]
  timer?: number
}

const clearNotice = (hook: BoardNotice) => {
  window.clearTimeout(hook.timer)
  hook.timer = undefined
  hook.el.textContent = ""
}

// WebKit can leave pointer focus on the main landmark through the patch.
// Keep deliberate keyboard focus, including a visit through the skip link.
const needsBoardFocus = () =>
  document.activeElement === document.body ||
  document.activeElement?.matches("#main:not(:focus-visible)")

interface NoticeSource {
  event: string
  message: (payload: unknown) => string | undefined
  restoreFocus?: () => void
}

export const createBoardNotice = (...sources: NoticeSource[]) =>
  createLiveViewHook<BoardNotice>({
    mounted: (hook) => {
      hook.listeners = sources.map(({ event, message, restoreFocus }) =>
        hook.handleEvent(event, (payload) => {
          const text = message(payload)
          if (!text) {
            return
          }

          clearNotice(hook)
          if (restoreFocus && needsBoardFocus()) {
            restoreFocus()
            if (needsBoardFocus()) {
              document.getElementById("wl-board-toggle")?.focus({ preventScroll: true })
            }
          }

          // Let the reader finish processing the new focus before announcing the result.
          hook.timer = window.setTimeout(() => {
            hook.timer = undefined
            hook.el.textContent = text
          }, 300)
        }),
      )
    },

    disconnected: clearNotice,

    destroyed: (hook) => {
      clearNotice(hook)
      for (const listener of hook.listeners ?? []) {
        hook.removeHandleEvent(listener)
      }
    },
  })

const roomMessage = (payload: unknown) => {
  if (typeof payload !== "object" || !payload || !("state" in payload)) {
    return
  }
  if (payload.state === "started") {
    return "Room started."
  }
  return payload.state === "ended" ? "Room ended." : undefined
}

export const WotexRoomNotice = createBoardNotice({
  event: "wotex:room-changed",
  message: roomMessage,

  restoreFocus: () => {
    document
      .querySelector<HTMLElement>(".wl-workbench-panel [data-canvas-close]")
      ?.focus({ preventScroll: true })
  },
})
