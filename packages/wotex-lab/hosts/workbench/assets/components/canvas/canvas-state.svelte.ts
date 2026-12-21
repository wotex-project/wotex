import {
  type Connection,
  type Edge,
  MarkerType,
  type Node,
  useNodesInitialized,
  type useSvelteFlow,
} from "@xyflow/svelte"
import { flushSync, onMount, tick, untrack } from "svelte"
import { pinGeometry } from "$lib/components/canvas/canvas-layout.ts"
import { menuLabels, resolveMenuKind } from "$lib/components/canvas/canvas-menu.ts"
import { contextMenuItems } from "$lib/components/canvas-context-menu/context-menu.ts"
import type { CanvasTool } from "$lib/components/canvas-tools/canvas-tools.svelte"
import type {
  CanvasEdge,
  CanvasNode,
  CanvasPin,
  CanvasViewport,
} from "$lib/islands/canvas-model.ts"
import type { IslandTransport, JsonValue } from "$lib/islands/types.ts"

interface CanvasStateOptions {
  readPayload: () => Record<string, JsonValue>
  readConnected: () => boolean
  readTransport: () => IslandTransport
  flow: ReturnType<typeof useSvelteFlow>
}

export const createCanvasState = ({
  readPayload,
  readConnected,
  readTransport,
  flow,
}: CanvasStateOptions) => {
  let root: HTMLDivElement
  let firstAction = $state<HTMLButtonElement>()
  let nodes = $state.raw<Node[]>([])
  let edges = $state.raw<Edge[]>([])
  // Insert the first connections one frame after node measurement. Creating
  // their labels in the observer callback can start a second resize loop.
  const measured = useNodesInitialized()
  let showEdges = $state(false)

  $effect(() => {
    if (showEdges || !measured.current || !nodes.length) {
      return
    }

    const frame = requestAnimationFrame(() => {
      showEdges = true
    })

    return () => cancelAnimationFrame(frame)
  })

  let pan = $state(false)

  let menu = $state<{
    kind: "node" | "edge"
    id: string
    x: number
    y: number
  } | null>(null)

  let error = $state("")

  const initialViewport = () => (readPayload().view as unknown as CanvasViewport[] | undefined)?.[0]

  const savedViewport = initialViewport()

  let viewport = $state(
    savedViewport ?? {
      x: 0,
      y: 0,
      zoom: 1,
    },
  )

  let width = $state(0)
  let height = $state(0)
  let layoutRevision = ""
  let saving = $state(false)
  let changingPin = $state.raw<{ id: string }>()
  let openingDocumentation = false
  let lastSelection = ""
  let saved = $state(false)
  let focusOrigin: {
    element: HTMLElement | SVGElement
    id: string | null
    edge: boolean
    label: string | null
  } | null = null
  const menuNode = $derived(nodes.find((n) => n.id === menu?.id))
  const menuOperations = $derived(
    menuNode?.type === "thing" ? ((menuNode.data as CanvasNode).operations ?? []) : [],
  )

  const openMenu = async (kind: "node" | "edge", id: string, event: MouseEvent | KeyboardEvent) => {
    event.preventDefault()
    event.stopPropagation()
    const bounds = root.getBoundingClientRect()
    rememberFocus(event.target)
    const anchor =
      event.target instanceof Element
        ? (event.target.closest("button,[data-id]") ?? event.target)
        : root
    const target = anchor.getBoundingClientRect()
    const x = "clientX" in event && event.clientX ? event.clientX : target.x + target.width / 2
    const y = "clientY" in event && event.clientY ? event.clientY : target.y + target.height / 2
    menu = {
      kind,
      id,
      x: x - bounds.left,
      y: y - bounds.top,
    }
    if (kind === "node") {
      nodes = nodes.map((node) => ({
        ...node,
        selected: node.id === id,
      }))
      edges = edges.map((edge) => ({
        ...edge,
        selected: false,
      }))
    } else {
      selectEdge(id)
    }
    await tick()
    firstAction?.focus()
  }

  const open = (id: string, event: MouseEvent) => openMenu("node", id, event)

  const validConnection = (connection: Connection | Edge) => {
    if (!readConnected()) {
      return false
    }
    const source = nodes.find((node) => node.id === connection.source)
    const target = nodes.find((node) => node.id === connection.target)
    return Boolean(
      source &&
        target &&
        ((source.data.kind === "thing" &&
          target.data.kind === "process" &&
          ["temperature", "power"].includes(connection.targetHandle ?? "")) ||
          (source.data.kind === "process" &&
            target.id === "thing-actuator" &&
            connection.targetHandle === "input")),
    )
  }

  const proposeConnection = (connection: Connection): false => {
    if (!readConnected()) {
      return false
    }
    menu = null
    error = ""
    void readTransport()
      .push("propose_connection", {
        connection: {
          source: connection.source,
          target: connection.target,
          target_handle: connection.targetHandle ?? "",
        },
      })
      .then((reply) => {
        if (
          !reply ||
          Array.isArray(reply) ||
          typeof reply !== "object" ||
          reply.status !== "accepted"
        ) {
          error = "No compatible connection for these endpoints."
        }
      })
      .catch(() => {
        error = "Reconnect to configure connections."
      })
    // The server adds an applied edge; Svelte Flow must not add this draft.
    return false
  }

  const markUnsaved = () => {
    saved = false
  }

  const dismissMenu = () => {
    menu = null
  }

  const inspectEdge = ({ edge }: { edge: Edge }) => {
    void send("inspect_connection", edge.id)
  }

  const openEdgeMenu = ({ edge, event }: { edge: Edge; event: MouseEvent | KeyboardEvent }) => {
    void openMenu("edge", edge.id, event)
  }

  const openNodeMenu = ({ node, event }: { node: Node; event: MouseEvent }) => {
    void open(node.id, event)
  }

  const toolActions = {
    select: () => {
      pan = false
    },

    pan: () => {
      pan = true
    },

    add: () => {
      void send("open", "add")
    },

    connections: () => {
      void send("open", "connections")
    },

    metrics: () => {
      void send("open", "metrics")
    },

    experiments: () => {
      void send("open", "experiments")
    },

    save: () => {
      void saveLayout()
    },

    fit: () => {
      void flow.fitView({ padding: 0.2, maxZoom: 1 })
    },
  }

  const selectTool = (tool: CanvasTool) => toolActions[tool]()

  const menuKind = $derived(resolveMenuKind(menu?.kind, menuNode))

  const menuLabel = $derived(menuLabels[menuKind])

  const menuItems = $derived(
    contextMenuItems(
      menuKind,
      menuOperations,
      Boolean(menuNode?.data.auto_refresh),
      menuNode?.data.outcome !== null,
    ),
  )

  const chooseMenuAction = (action: string) => {
    if (action === "inspect") {
      void inspect()
      return
    }
    if (action === "metrics") {
      void send("open", "metrics")
      return
    }
    if (menu) {
      const { id } = menu
      const event = action as Parameters<typeof send>[0]
      if (["pin_refresh", "pin_pause", "pin_resume", "pin_remove"].includes(action)) {
        // Returning focus makes the reader speak the parent node's name immediately.
        // Keep the old Auto or Paused state out of that name until the host replies.
        const change = { id }
        flushSync(() => {
          changingPin = change
        })
        closeMenu()
        void send(event, id).finally(() => {
          if (changingPin === change) {
            changingPin = undefined
          }
        })
        return
      }
      void send(event, id)
    }
  }

  $effect(() => {
    const payload = readPayload()
    const incoming = payload.nodes as unknown as CanvasNode[]
    const connections = payload.edges as unknown as CanvasEdge[]
    const pins = (payload.pins ?? []) as unknown as CanvasPin[]
    const revision = String(payload.layout_revision ?? "0")
    const restore = layoutRevision !== "" && layoutRevision !== revision
    const selection = String(payload.selection ?? "")
    const select = selection !== "" && lastSelection !== selection
    lastSelection = selection
    const previous = new Map(untrack(() => nodes).map((node) => [node.id, node]))
    const focusedPin = root?.querySelector<HTMLElement>(
      ".svelte-flow__node-metric:focus-within, .svelte-flow__node-run_result:focus-within",
    )
    if (focusedPin && !pins.some((pin) => pin.id === focusedPin.dataset.id)) {
      // Move before the node disappears and the island parks focus on its boundary.
      restoreFocus(true)
    }
    nodes = [
      ...incoming.map((node) => ({
        ...previous.get(node.id),
        id: node.id,
        type: "thing",
        position: restore
          ? {
              x: node.x,
              y: node.y,
            }
          : (previous.get(node.id)?.position ?? {
              x: node.x,
              y: node.y,
            }),
        selected: select
          ? node.id === selection
          : (previous.get(node.id)?.selected ?? node.id === selection),
        ariaLabel: [node.title, `${node.value} ${node.unit}`.trim(), node.status]
          .filter(Boolean)
          .join(", "),
        data: {
          ...node,
          open,
          connectable: readConnected() && node.kind !== "entry",
        },
      })),
      ...pins.map((pin) => ({
        ...previous.get(pin.id),
        id: pin.id,
        type: pin.kind === "run" ? "run_result" : "metric",
        ...pinGeometry(pin, previous.get(pin.id), restore),
        selected: select
          ? pin.id === selection
          : (previous.get(pin.id)?.selected ?? pin.id === selection),
        ariaLabel: `${pin.title}, ${pin.kind === "run" ? pin.run_id : pin.source}, ${changingPin?.id === pin.id ? "Updating" : pin.state}`,
        data: {
          ...pin,
          open,
          changed: markUnsaved,
        },
      })),
    ]

    if (restore && Array.isArray(payload.view) && payload.view[0]) {
      viewport = payload.view[0] as unknown as CanvasViewport
    }

    layoutRevision = revision

    if (previous.size && pins.some((pin) => !previous.has(pin.id))) {
      void tick().then(() =>
        flow.fitView({
          padding: 0.2,
          maxZoom: 1,
        }),
      )
    }

    const previousEdges = new Map(untrack(() => edges).map((edge) => [edge.id, edge]))

    edges = connections.map((edge) => ({
      ...previousEdges.get(edge.id),
      id: edge.id,
      source: edge.source,
      target: edge.target,
      label: edge.label,
      sourceHandle: "output",
      targetHandle: edge.target_handle,
      type: "smoothstep",
      class: edge.kind === "proposal" ? "wl-canvas-proposal" : "wl-canvas-input",
      markerEnd: {
        type: MarkerType.ArrowClosed,
        color: "var(--wl-canvas-muted)",
      },
      focusable: true,
      ariaRole: "button",
      ariaLabel: `Configure ${edge.label} connection`,
      domAttributes: {
        onkeydown: (event: KeyboardEvent) => {
          if (["Enter", " "].includes(event.key)) {
            event.preventDefault()
            event.stopPropagation()
            void send("inspect_connection", edge.id)
          } else if (event.key === "ContextMenu" || (event.key === "F10" && event.shiftKey)) {
            void openMenu("edge", edge.id, event)
          }
        },
      },
    }))
  })

  const inspect = async () => {
    if (!readConnected() || !menu) {
      return
    }
    const { id, kind } = menu
    menu = null
    await send(kind === "edge" ? "inspect_connection" : "inspect", id)
  }

  const send = async (
    event:
      | "inspect"
      | "inspect_connection"
      | "open"
      | "read"
      | "observe"
      | "pause"
      | "statistics"
      | "sources"
      | "pin_refresh"
      | "pin_pause"
      | "pin_resume"
      | "pin_remove"
      | "pin_open_run",
    id: string,
  ) => {
    if (!readConnected()) {
      return
    }
    if (event === "inspect_connection") {
      selectEdge(id)
    }
    menu = null
    error = ""
    try {
      const reply = await readTransport().push(event, {
        id,
      })
      if (
        reply &&
        !Array.isArray(reply) &&
        typeof reply === "object" &&
        (reply.status === "accepted" || (reply.status === "rejected" && reply.feedback === "host"))
      ) {
        return
      }
      error = "Selection changed. Reopen it."
    } catch {
      error = "Reconnect to continue."
    }
  }

  const currentLayout = () => {
    return {
      positions: nodes.map((n) => ({
        id: n.id,
        ...n.position,
        ...(["metric", "run_result"].includes(n.type ?? "")
          ? {
              width: n.width ?? 360,
              height: n.height ?? 280,
            }
          : {}),
      })),
      viewport: {
        x: viewport.x,
        y: viewport.y,
        zoom: viewport.zoom,
      },
    }
  }

  onMount(() => {
    let restoreAfterPatch = false

    const requestFocusRestore = (event: Event) => {
      if (event instanceof CustomEvent && event.detail?.patched === true) {
        restoreAfterPatch = false
        restoreFocus()
        return
      }
      restoreAfterPatch = true
    }

    const afterPatch = () => {
      if (!restoreAfterPatch) {
        return
      }
      restoreAfterPatch = false
      void tick().then(() => restoreFocus())
    }

    const recordFocus = (event: FocusEvent) => rememberFocus(event.target)

    // The flow wrapper selects an idle node on Escape and blurs a selected one.
    // Leave nested controls and menus in charge of their own Escape handling.
    const deselectNode = (event: KeyboardEvent) => {
      if (
        event.key !== "Escape" ||
        event.isComposing ||
        event.defaultPrevented ||
        !(event.target instanceof HTMLElement) ||
        !event.target.matches(".svelte-flow__node")
      ) {
        return
      }
      event.preventDefault()
      event.stopPropagation()
      const id = event.target.dataset.id
      nodes = nodes.map((node) =>
        node.id === id && node.selected
          ? {
              ...node,
              selected: false,
            }
          : node,
      )
    }

    const contextKey = (event: KeyboardEvent) => {
      if (
        menu ||
        !(event.target instanceof Element) ||
        !(event.key === "ContextMenu" || (event.key === "F10" && event.shiftKey))
      ) {
        return
      }
      const node = event.target.closest<HTMLElement>(".svelte-flow__node")
      const id = node?.dataset.id
      if (id) {
        void openMenu("node", id, event)
      }
    }

    const openDocumentation = (event: Event) => {
      event.preventDefault()
      if (openingDocumentation) {
        return
      }
      if (!readConnected()) {
        error = "Reconnect to open documentation without losing this view."
        return
      }
      openingDocumentation = true
      error = ""
      void readTransport()
        .push("open_documentation", {
          view: {
            layout: currentLayout(),
            selection: nodes.find((n) => n.selected)?.id ?? "",
          },
        })
        .then((reply) => {
          if (
            reply &&
            !Array.isArray(reply) &&
            typeof reply === "object" &&
            reply.status === "accepted"
          ) {
            readTransport().navigate("document", "/docs/start/")
          } else {
            error = "View changed. Open documentation again."
          }
        })
        .catch(() => {
          error = "Reconnect to open documentation without losing this view."
        })
        .finally(() => {
          openingDocumentation = false
        })
    }

    window.addEventListener("wotex:open-documentation", openDocumentation)
    window.addEventListener("wotex:restore-canvas-focus", requestFocusRestore)
    window.addEventListener("phx:page-loading-stop", afterPatch)
    root.addEventListener("focusin", recordFocus)
    root.addEventListener("keydown", deselectNode, true)
    root.addEventListener("keydown", contextKey)

    return () => {
      window.removeEventListener("wotex:open-documentation", openDocumentation)
      window.removeEventListener("wotex:restore-canvas-focus", requestFocusRestore)
      window.removeEventListener("phx:page-loading-stop", afterPatch)
      root.removeEventListener("focusin", recordFocus)
      root.removeEventListener("keydown", deselectNode, true)
      root.removeEventListener("keydown", contextKey)
    }
  })

  const saveLayout = async () => {
    if (!readConnected() || saving) {
      return
    }
    saving = true
    error = ""
    saved = false
    try {
      const reply = await readTransport().push("save_layout", {
        layout: currentLayout(),
      })
      if (
        reply &&
        !Array.isArray(reply) &&
        typeof reply === "object" &&
        reply.status === "accepted"
      ) {
        saved = true
      } else {
        error = "Layout was not saved. Reconnect and try again."
      }
    } catch {
      error = "Reconnect to save this layout."
    } finally {
      saving = false
    }
  }

  const closeMenu = () => {
    menu = null
    restoreFocus()
  }

  const selectEdge = (id: string) => {
    edges = edges.map((edge) => ({
      ...edge,
      selected: edge.id === id,
    }))
    nodes = nodes.map((node) => ({
      ...node,
      selected: false,
    }))
  }

  const rememberFocus = (target: EventTarget | null) => {
    if (!(target instanceof Element) || target.closest('[role="menu"]')) {
      return
    }
    const element = target.closest<HTMLElement | SVGElement>("button,[tabindex]")
    if (!element || !root.contains(element)) {
      return
    }
    const object = element.closest(".svelte-flow__node,.svelte-flow__edge")
    focusOrigin = {
      element,
      id: object?.getAttribute("data-id") ?? null,
      edge: Boolean(object?.matches(".svelte-flow__edge")),
      label: element.getAttribute("aria-label"),
    }
  }

  const restoredTarget = () => {
    let object: HTMLElement | SVGElement | null = null
    if (focusOrigin?.id) {
      const selector = focusOrigin.edge ? ".svelte-flow__edge" : ".svelte-flow__node"
      object = root.querySelector<HTMLElement | SVGElement>(
        `${selector}[data-id="${CSS.escape(focusOrigin.id)}"]`,
      )
    }
    if (focusOrigin?.label) {
      return (
        (object ?? root).querySelector<HTMLElement | SVGElement>(
          `[aria-label="${CSS.escape(focusOrigin.label)}"]`,
        ) ?? object
      )
    }
    return object
  }

  const coveringPanelClose = (target: Element) => {
    const { x, y, width, height } = target.getBoundingClientRect()
    // The menu is still mounted until the next Svelte update.
    return document
      .elementsFromPoint(x + width / 2, y + height / 2)
      .find((element) => !element.closest(".wl-canvas-context"))
      ?.closest("aside")
      ?.querySelector<HTMLElement>("[data-canvas-close]")
  }

  const restoreFocus = (removed = false) => {
    let target: HTMLElement | SVGElement | null = removed ? null : (focusOrigin?.element ?? null)
    if (target && !target.isConnected) {
      target = restoredTarget()
    }
    if (!target || target.matches(":disabled") || !target.isConnected || !visibleInCanvas(target)) {
      target = focusOrigin
        ? root.querySelector<HTMLButtonElement>(
            '.wl-canvas-tools [aria-label="Connections"]:not(:disabled)',
          )
        : null
    }
    const close = target && coveringPanelClose(target)
    if (close) {
      close.focus()
      return
    }
    const destination = target ?? document.getElementById("wl-board-toggle")
    destination?.focus({
      preventScroll: true,
    })
  }

  const visibleInCanvas = (target: Element) => {
    const rect = target.getBoundingClientRect()
    const bounds = root.getBoundingClientRect()
    return (
      (rect.width > 0 || rect.height > 0) &&
      rect.right > bounds.left &&
      rect.left < bounds.right &&
      rect.bottom >= bounds.top &&
      rect.top <= bounds.bottom
    )
  }

  return {
    get root() {
      return root
    },

    set root(value: HTMLDivElement) {
      root = value
    },

    get firstAction() {
      return firstAction
    },

    set firstAction(value: HTMLButtonElement | undefined) {
      firstAction = value
    },

    get nodes() {
      return nodes
    },

    set nodes(value: Node[]) {
      nodes = value
    },

    get edges() {
      return showEdges ? edges : []
    },

    set edges(value: Edge[]) {
      if (showEdges) {
        edges = value
      }
    },

    get viewport() {
      return viewport
    },

    set viewport(value: CanvasViewport) {
      viewport = value
    },

    get width() {
      return width
    },

    // Showing the semantic fallback hides this subtree. Keep the last measured
    // extent so the flow, its unsaved viewport and focus targets stay mounted.
    set width(value: number) {
      if (value > 0) {
        width = value
      }
    },

    get height() {
      return height
    },

    set height(value: number) {
      if (value > 0) {
        height = value
      }
    },

    get menu() {
      return menu
    },

    get pan() {
      return pan
    },

    get error() {
      return error
    },

    get saving() {
      return saving
    },

    get saved() {
      return saved
    },

    get savedViewport() {
      return savedViewport
    },

    get menuItems() {
      return menuItems
    },

    get menuLabel() {
      return menuLabel
    },

    validConnection,
    proposeConnection,
    inspectEdge,
    openEdgeMenu,
    openNodeMenu,
    markUnsaved,
    dismissMenu,
    selectTool,
    chooseMenuAction,
    closeMenu,
  }
}

export type CanvasState = ReturnType<typeof createCanvasState>
