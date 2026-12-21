import { createBoardNotice } from "$lib/board-notice.ts"

const pinMessage = (payload: unknown) => {
  if (typeof payload !== "object" || !payload || !("kind" in payload)) {
    return
  }
  if (payload.kind === "metric") {
    return "Metric pinned to the board."
  }
  return payload.kind === "run" ? "Run result pinned to the board." : undefined
}

const restoreFocus = () => {
  // A successful pin removes the panel and its submitter before this event.
  document
    .querySelector("[data-wotex-island='canvas'][data-wotex-island-state='mounted']")
    ?.dispatchEvent(
      new CustomEvent("wotex:restore-canvas-focus", { bubbles: true, detail: { patched: true } }),
    )
}

const updateMessage = (payload: unknown) => {
  if (
    typeof payload === "object" &&
    payload &&
    "message" in payload &&
    typeof payload.message === "string"
  ) {
    return payload.message
  }
  return undefined
}

export const WotexPinNotice = createBoardNotice(
  { event: "wotex:board-pinned", message: pinMessage, restoreFocus },
  { event: "wotex:pin-updated", message: updateMessage },
)
