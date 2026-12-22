defmodule WotexLabWorkbenchWeb.Components.BoardSearch do
  @moduledoc """
  Finds Things, processes, Directory entries and pins on the board. It changes nothing.
  """

  use Phoenix.Component

  alias Phoenix.LiveView.JS
  alias WotexLabWorkbench.Canvas

  attr(:things, :list, required: true)
  attr(:runs, :list, required: true)
  attr(:readings, :map, required: true)
  attr(:connections, :map, required: true)
  attr(:board, :map, required: true)
  attr(:query, :string, required: true)
  attr(:error, :string, default: nil)
  attr(:focus_id, :string, default: nil)

  @doc "Renders a searchable list without reading a Property or querying a pin."
  @spec board_search(map()) :: Phoenix.LiveView.Rendered.t()
  def board_search(assigns) do
    nodes =
      Canvas.props(assigns.things, assigns.runs, assigns.readings, nil, assigns.connections)[
        "nodes"
      ]

    entries = Enum.map(nodes, &node_entry/1) ++ Enum.map(assigns.board.pins, &pin_entry/1)

    terms =
      assigns.query
      |> String.downcase()
      |> String.split()

    results =
      entries
      |> Enum.filter(fn entry ->
        text = String.downcase(Enum.join([entry.title, entry.detail, entry.kind], " "))
        Enum.all?(terms, &String.contains?(text, &1))
      end)
      |> Enum.sort_by(&{String.downcase(&1.title), &1.id})

    focus =
      if Enum.any?(results, &(&1.id == assigns.focus_id)),
        do: "#wl-search-result-#{assigns.focus_id}",
        else: "#wl-board-search-query"

    assigns = assign(assigns, results: results, total: length(entries), focus: focus)

    ~H"""
    <div
      id="wl-board-search-content"
      class="wl-stack"
      data-focus-target={@focus}
      data-results-for={@query}
      phx-hook="WotexBoardSearch"
    >
      <form id="wl-board-search-form" phx-change="search_board" phx-submit="search_board">
        <label class="wl-sr-only" for="wl-board-search-query">Search board</label>
        <input
          id="wl-board-search-query"
          name="query"
          type="search"
          value={@query}
          maxlength="128"
          autocomplete="off"
          spellcheck="false"
          placeholder="Things, processes, pins…"
          aria-describedby="wl-board-search-status"
        />
        <button
          :if={@query != "" || @error}
          type="button"
          class="wl-panel-close"
          aria-label="Clear search"
          phx-click={
            JS.dispatch("wotex:clear-board-search")
            |> JS.push("clear_board_search")
          }
        ><img class="wl-menu-icon" src="/icons/x.svg" alt="" width="14" height="14" /></button>
      </form>
      <p :if={@error} role="alert" class="wl-connection-error">{@error}</p>
      <% summary = search_status(@results, @total) %>
      <p class="wl-muted">
        <span id="wl-board-search-count" aria-hidden="true">{summary}</span>
        <span
          id="wl-board-search-status"
          role="status"
          aria-atomic="true"
          class="wl-sr-only"
          phx-update="ignore"
        >{summary}</span>
      </p>
      <ul id="wl-board-search-results" class="wl-board-search-results" aria-label="Board results">
        <li :for={entry <- @results}>
          <button
            id={"wl-search-result-#{entry.id}"}
            type="button"
            phx-click="inspect_board_result"
            phx-value-id={entry.id}
            aria-label={"Inspect #{entry.title}"}
          >
            <img class="wl-menu-icon" src={"/icons/#{entry.icon}.svg"} alt="" width="16" height="16" />
            <span><strong>{entry.title}</strong><small>{entry.detail}</small></span>
            <small>{entry.kind}</small>
          </button>
        </li>
      </ul>
    </div>
    """
  end

  defp search_status(_, 0), do: "Your board is empty"
  defp search_status([], _), do: "No matches"
  defp search_status([_], _), do: "1 result"
  defp search_status(results, _), do: "#{length(results)} results"

  defp node_entry(node) do
    {kind, icon} =
      case node["kind"] do
        "process" -> {"Process", "flask-conical"}
        "entry" -> {"Directory entry", "book-open"}
        _ -> {"Thing", "waypoints"}
      end

    %{id: node["id"], title: node["title"], detail: node["identity"], kind: kind, icon: icon}
  end

  defp pin_entry(%{kind: :run} = pin) do
    %{
      id: pin.id,
      title: pin.title,
      detail: "#{pin.run_id} · #{pin.source_mode}",
      kind: "Run pin",
      icon: "chart-no-axes-combined"
    }
  end

  defp pin_entry(pin) do
    %{
      id: pin.id,
      title: pin.title,
      detail: "#{pin.metric} · Room history",
      kind: "Metric pin",
      icon: "chart-no-axes-combined"
    }
  end
end
