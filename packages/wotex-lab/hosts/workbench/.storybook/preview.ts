import type { Preview } from "@storybook/svelte-vite"
import "$lib/design-system/design-system.css"
import "$lib/islands/design-system.css"

document.documentElement.setAttribute("data-wotex-design-system", "")
document.documentElement.setAttribute("data-wotex-theme", "light")

const preview: Preview = {
  globalTypes: {
    appearance: {
      description: "Preview appearance",
      toolbar: {
        title: "Appearance",
        icon: "paintbrush",
        items: [
          { value: "light", title: "Light" },
          { value: "dark", title: "Dark" },
          { value: "contrast", title: "High contrast" },
          { value: "system", title: "System" },
        ],
      },
    },
  },
  initialGlobals: { appearance: "light" },
  decorators: [
    (story, { globals }) => {
      const appearance: unknown = globals.appearance
      const theme =
        appearance === "dark" || appearance === "contrast" || appearance === "system"
          ? appearance
          : "light"
      document.documentElement.setAttribute("data-wotex-theme", theme)
      return story()
    },
  ],
  parameters: {
    a11y: {
      test: "error",
    },
    backgrounds: {
      disable: true,
    },
    controls: {
      expanded: true,
    },
    layout: "padded",
  },
}

export default preview
