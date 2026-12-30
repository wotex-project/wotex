defmodule WotexLabWorkbenchWeb.RehearsalLive do
  @moduledoc """
  A disposable, session-scoped capability rehearsal. Each connected view
  starts a fresh trace, even when it shares a session with an open room.
  """

  use WotexLabWorkbenchWeb, :live_view

  alias WotexLabWorkbench.Rehearsals
  alias WotexLabWorkbenchWeb.Components.Rehearsal
  alias WotexLabWorkbenchWeb.Scope

  @impl Phoenix.LiveView
  def mount(_, _, %{assigns: %{scope: nil}} = socket), do: {:ok, socket}

  def mount(_, _, socket) do
    {:ok, session} = Rehearsals.new("combined")
    {:ok, present(socket, session)}
  end

  @impl Phoenix.LiveView
  def handle_event(event, params, socket) do
    case Scope.verify(socket) do
      {:ok, scope} ->
        verified = assign(socket, :scope, scope)
        {:noreply, change(verified, event, params)}

      {:error, error} ->
        {:noreply,
         assign(socket,
           scope: nil,
           session: nil,
           revision: nil,
           denied: Atom.to_string(error.code)
         )}
    end
  end

  defp change(socket, "choose", %{"value" => ""} = params) do
    change(socket, "choose", Map.delete(params, "value"))
  end

  defp change(socket, "choose", %{"revision" => revision, "choice" => choice} = params)
       when map_size(params) == 2 and is_binary(revision) do
    with true <- revision == socket.assigns.revision,
         {:ok, session} <- Rehearsals.choose(socket.assigns.session, choice) do
      present(socket, session)
    else
      _ -> dismiss(socket)
    end
  end

  defp change(socket, _, _), do: dismiss(socket)

  defp dismiss(socket) do
    assign(socket, :notice, "This control is out of date. Choose again from the current step.")
  end

  defp present(socket, session) do
    revision = Base.url_encode64(:crypto.strong_rand_bytes(16), padding: false)
    assign(socket, session: session, revision: revision, notice: nil)
  end

  @impl Phoenix.LiveView
  def render(assigns) do
    ~H"""
    <%= if @scope do %>
      <main
        id="main"
        class="wotex-lab wl-rehearsal"
        data-wotex-design-system
        data-wotex-theme={@scope.theme != "system" && @scope.theme}
        data-theme={@scope.theme != "system" && @scope.theme}
      >
        <div class="wl-rehearsal-content">
          <header class="wl-page-header">
            <.link navigate="/" class="wl-nav-link">
              <img src="/icons/chevron-left.svg" alt="" width="16" height="16" /> Back to board
            </.link>
            <p class="wl-eyebrow">Local simulation</p>
          </header>
          <h1>Rehearse a change</h1>
          <p>These controls only change the simulation. They never operate a Thing.</p>
          <Rehearsal.choices session={@session} revision={@revision} />
          <p :if={@notice} id="rehearsal-notice" class="wl-flash wl-flash-error" role="alert">
            {@notice}
          </p>
          <div class="wl-rehearsal-grid">
            <section class="wl-card" aria-labelledby="sample-title">
              <div class="wl-card-heading">
                <h2 id="sample-title">Observations</h2>
                <a class="wl-rehearsal-jump" href="#rehearsal-outcome">Go to outcome</a>
              </div>
              <p>{@session.description}</p>
              <Rehearsal.readings session={@session} revision={@revision} />
            </section>
            <div class="wl-stack">
              <Rehearsal.decision session={@session} revision={@revision} />
              <Rehearsal.sources session={@session} revision={@revision} />
              <Rehearsal.history session={@session} />
            </div>
          </div>
        </div>
      </main>
    <% else %>
      <main id="main" class="wotex-lab wl-denied" data-wotex-design-system>
        <.error_state title="Session denied" code={@denied} message="Open a fresh session to continue.">
          <:action><a class="wl-button wl-button-primary" href="/session/new">New session</a></:action>
        </.error_state>
      </main>
    <% end %>
    """
  end
end
