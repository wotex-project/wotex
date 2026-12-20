defmodule WotexLabWorkbenchWeb.Storybook.ReviewLive do
  @moduledoc """
  Renders inert review examples in the development catalogue.

  The seed describes a connection, never opens one and has no command
  target. Local notes and disclosures remain native browser controls.
  """

  use Phoenix.LiveComponent

  alias Phoenix.LiveView.JS
  alias WotexLabWorkbench.Storybook.DesignContract

  @impl Phoenix.LiveComponent
  def update(assigns, socket) do
    {:ok,
     socket
     |> assign(assigns)
     |> assign_new(:theme, fn -> :system end)
     |> assign_new(:examples, fn -> DesignContract.review_examples() end)
     |> assign(:contract, DesignContract.current())}
  end

  @impl Phoenix.LiveComponent
  def render(assigns) do
    ~H"""
    <div
      role="region"
      aria-label="Action review examples"
      class="wotex-lab wl-review-examples"
      data-wotex-design-system={@contract["schema_version"]}
      data-wotex-theme={@theme || :system}
      data-wotex-token-digest={@contract["token_digest"]}
      data-wotex-component-digest={@contract["component_registry_digest"]}
      data-wotex-fixture-digest={@contract["story_fixture_digest"]}
      data-wotex-stylesheet-digest={@contract["stylesheet_digest"]}
    >
      <p>These examples are local. Notes stay on the page and no Action runs.</p>
      <%= case @examples do %>
        <% {:ok, rows} -> %>
          <.example
            :for={row <- rows}
            id={row["id"]}
            digest={row["digest"]}
            payload={row["payload"]}
            snapshot={row["payload"]["snapshot"]}
          />
        <% {:error, _} -> %>
          <p role="alert">Review examples unavailable. Regenerate the Mix seeds.</p>
      <% end %>
    </div>
    """
  end

  defp example(assigns) do
    ~H"""
    <section
      id={"example-" <> @id}
      class="wl-review-example"
      aria-labelledby={@id <> "-title"}
      phx-hook="WotexLabStoryProfile"
      phx-mounted={JS.ignore_attributes(["data-layout-profile"])}
      data-fixture-id={@id}
      data-fixture-payload-digest={@digest}
      data-story-payload={JSON.encode!(@payload)}
    >
      <div class="wl-review-content">
        <div>
          <h2 id={@id <> "-title"}>{@snapshot["title"]}</h2>
          <p role={if @snapshot["state"] in ~w(denied invalid), do: "alert", else: "status"}>
            {@snapshot["message"]}
          </p>
          <p>
            {@snapshot["run"]} · Revision {@snapshot["revision"]} · {if @snapshot["connected"],
              do: "Connected",
              else: "Offline"}
          </p>
          <p :if={@snapshot["command"]}>Command <code>{@snapshot["command"]}</code></p>
        </div>
        <div>
          <p :if={@snapshot["proposal"]}>
            {@snapshot["proposal"]["thing"]} · {@snapshot["proposal"]["action"]} · {@snapshot[
              "proposal"
            ]["input"]}
          </p>
          <details open={@payload["local"]["details"]}>
            <summary>Example digest</summary>
            <code>{@digest}</code>
          </details>
        </div>
        <label for={@id <> "-note"}>
          Local note
          <input
            id={@id <> "-note"}
            type="text"
            maxlength="64"
            data-wotex-focus-key={@id <> "-note"}
            value={@payload["local"]["draft"]}
          />
        </label>
      </div>
    </section>
    """
  end
end
