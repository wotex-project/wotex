<script lang="ts">
  import { componentStory } from "$lib/catalogue/index.ts"
  import "$lib/catalogue/review-examples/review-examples.css"
  import { observeLayoutProfile } from "$lib/layout-profile.ts"
  import Input from "$lib/primitives/input/input.svelte"

  const examples = componentStory("review", "States")
</script>

<section class="wl-review-examples" aria-label="Action review examples">
  <p>These examples are local. Notes stay on the page and no Action runs.</p>

  {#each examples as { id, digest, payload } (id)}
    {@const snapshot = payload.snapshot}
    <section
      class="wl-review-example"
      aria-labelledby={`${id}-title`}
      data-fixture-id={id}
      data-fixture-payload-digest={digest}
      data-story-payload={JSON.stringify(payload)}
      {@attach observeLayoutProfile}
    >
      <div class="wl-review-content">
        <div>
          <h2 id={`${id}-title`}>{snapshot.title}</h2>
          <p role={["denied", "invalid"].includes(snapshot.state) ? "alert" : "status"}>
            {snapshot.message}
          </p>
          <p>
            {snapshot.run}
            · Revision {snapshot.revision} · {snapshot.connected ? "Connected" : "Offline"}
          </p>
          {#if snapshot.command}
            <p>Command <code>{snapshot.command}</code></p>
          {/if}
        </div>
        <div>
          {#if snapshot.proposal}
            <p>
              {snapshot.proposal.thing}
              · {snapshot.proposal.action} · {snapshot.proposal.input}
            </p>
          {/if}
          <details open={payload.local.details}>
            <summary>Example digest</summary>
            <code>{digest}</code>
          </details>
        </div>
        <label for={`${id}-note`}>
          Local note
          <Input
            id={`${id}-note`}
            type="text"
            maxlength={64}
            data-wotex-focus-key={`${id}-note`}
            value={payload.local.draft}
          />
        </label>
      </div>
    </section>
  {/each}
</section>
