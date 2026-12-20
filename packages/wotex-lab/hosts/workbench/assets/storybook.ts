import "$lib/catalogue/review-examples/review-examples.css"
import "$lib/islands/design-system.css"
import { WotexLabSvelteIsland } from "$lib/islands/hook.ts"
import { observeLayoutProfile } from "$lib/layout-profile.ts"
import { createLiveViewHook } from "$lib/live-view-hook.ts"

interface StorybookRegistry {
  Hooks?: Record<string, unknown>
  LiveSocketOptions?: Record<string, unknown>
  Params?: Record<string, unknown>
  Phoenix?: unknown
  LiveView?: unknown
  Uploaders?: Record<string, unknown>
}

declare global {
  interface Window {
    storybook?: StorybookRegistry
  }
}

const storybook = window.storybook ?? {}

const createProfileHook = () => {
  const cleanups = new WeakMap<HTMLElement, () => void>()

  return createLiveViewHook<{ el: HTMLElement }>({
    mounted: ({ el }) => {
      cleanups.get(el)?.()
      cleanups.set(el, observeLayoutProfile(el))
    },

    destroyed: ({ el }) => {
      cleanups.get(el)?.()
      cleanups.delete(el)
    },
  })
}

window.storybook = {
  ...storybook,
  Hooks: {
    ...storybook.Hooks,
    WotexLabSvelteIsland,
    WotexLabStoryProfile: createProfileHook(),
  },
}
