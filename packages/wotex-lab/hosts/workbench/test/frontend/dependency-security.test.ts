import assert from "node:assert/strict"
import { createRequire } from "node:module"
import test from "node:test"

const requirePlugin = createRequire(import.meta.resolve("@sveltejs/vite-plugin-svelte"))

test("the installed Svelte Vite plugin uses its own config merger", () => {
  assert.throws(() => requirePlugin.resolve("deepmerge/package.json"), {
    code: "MODULE_NOT_FOUND",
  })
})
