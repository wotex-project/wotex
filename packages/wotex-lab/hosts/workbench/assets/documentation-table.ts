// A table that fits needs no tab stop. One that scrolls sideways must accept
// focus so that the arrow keys can reach its hidden columns.
const updateTable = (table: HTMLElement) => {
  if (table.scrollWidth > table.clientWidth) {
    table.tabIndex = 0
  } else if (document.activeElement !== table) {
    table.removeAttribute("tabindex")
  }
}

export const mountTables = (root: HTMLElement, signal: AbortSignal) => {
  const tables = root.querySelectorAll<HTMLElement>("article table")
  const observer = new ResizeObserver((entries) => {
    for (const { target } of entries) {
      const table = target.closest<HTMLElement>("table")
      if (table) {
        updateTable(table)
      }
    }
  })
  for (const table of tables) {
    // The body can outgrow a table whose own box keeps its width.
    for (const element of [table, ...table.querySelectorAll("tbody")]) {
      observer.observe(element)
    }
    table.addEventListener("blur", () => updateTable(table), { signal })
  }
  signal.addEventListener("abort", () => observer.disconnect(), { once: true })
}
