<script lang="ts">
  import { createStoryTransport, islandStory, storyFixture } from "$lib/catalogue/index.ts"
  import Chart from "$lib/islands/chart/chart.svelte"
  import DataGrid from "$lib/islands/data-grid/data-grid.svelte"
  import Tabs from "$lib/islands/tabs/tabs.svelte"
  import type { IslandTransport } from "$lib/islands/types.ts"
  import { observeLayoutProfile } from "$lib/layout-profile.ts"

  const examples = [
    { id: storyFixture("chart").id, component: Chart, payload: islandStory("chart") },
    { id: storyFixture("data-grid").id, component: DataGrid, payload: islandStory("data-grid") },
    { id: storyFixture("tabs").id, component: Tabs, payload: islandStory("tabs") },
  ]

  const mock = createStoryTransport()
  let interactions = $state(0)

  const transport: IslandTransport = {
    ...mock,

    push: (...args) => {
      interactions += 1
      return mock.push(...args)
    },
  }
</script>

<p>Local examples use a mock connection. No events reach the server.</p>
<output data-story-events={interactions}
  >{interactions}
  local {interactions === 1 ? "interaction" : "interactions"}</output
>

{#each examples as example (example.id)}
  <section
    data-fixture-id={example.id}
    data-story-payload={JSON.stringify(example.payload)}
    {@attach observeLayoutProfile}
  >
    <example.component payload={example.payload} {transport} />
  </section>
{/each}
