defmodule WotexLabWorkbenchWeb.WorkbenchLive do
  @moduledoc """
  The page of the Workbench: experiments, runs, Things, metrics and evidence.

  Opening the page or connecting again only reads what exists. Each event first checks the
  session. Commands, such as running an experiment or approving an Action, are separate events.

  Input for an experiment stays when the user makes a mistake or opens the documentation.
  Changing a field checks the input, but starts nothing.

  This module receives the events and has the template. The work is done in the modules below
  it, such as `WotexLabWorkbenchWeb.WorkbenchLive.Commands` and
  `WotexLabWorkbenchWeb.WorkbenchLive.Pins`.
  """

  use WotexLabWorkbenchWeb, :live_view

  import WotexLabWorkbenchWeb.Components.{
    BoardSearch,
    Connections,
    EvidenceView,
    ExperimentsView,
    MetricComposer,
    MetricsView,
    RunPin,
    RunView,
    ThingsView,
    Workspace
  }

  import WotexLabWorkbenchWeb.WorkbenchLive.Commands,
    only: [
      command: 3,
      reject_review: 1,
      review: 5,
      room_notice: 2,
      start_experiment: 3,
      start_room: 2
    ]

  import WotexLabWorkbenchWeb.WorkbenchLive.ConnectionEditor,
    only: [
      configure_connection: 3,
      connection_choice: 3,
      connection_error: 0,
      connection_failure: 2,
      connection_focus: 1,
      connection_form: 1,
      edit_connection: 3
    ]

  import WotexLabWorkbenchWeb.WorkbenchLive.Drafts,
    only: [experiment_draft: 2, experiment_forms: 0, metric_draft: 1]

  import WotexLabWorkbenchWeb.WorkbenchLive.Feedback,
    only: [deny: 2, error_flash: 2, reject_event: 2]

  import WotexLabWorkbenchWeb.WorkbenchLive.Investigations,
    only: [
      admit_prompt: 1,
      cancel_investigation_on_navigation: 1,
      investigation_available: 0,
      investigation_context: 2,
      investigation_failure: 2,
      investigation_results: 1,
      investigation_state: 0,
      link_metric_sources: 2,
      metrics_prompt_reason: 2,
      provider_status: 0,
      put_prompt: 2,
      valid_prompt?: 1
    ]

  import WotexLabWorkbenchWeb.WorkbenchLive.IslandEvents,
    only: [admit_island_event: 3, resync_island: 2]

  import WotexLabWorkbenchWeb.WorkbenchLive.Observations, only: [stop_observations: 1]

  import WotexLabWorkbenchWeb.WorkbenchLive.Pins,
    only: [
      change_board: 2,
      pin_action: 3,
      report_pin_refresh: 2,
      run_pin?: 2,
      selected_pin: 2,
      start_pin_refresh: 2
    ]

  import WotexLabWorkbenchWeb.WorkbenchLive.RoomCalls, only: [room_history: 1]

  import WotexLabWorkbenchWeb.WorkbenchLive.RoomState,
    only: [load_board: 1, load_connections: 1, refresh: 1, refresh_run_state: 1, revise_islands: 1]

  import WotexLabWorkbenchWeb.WorkbenchLive.Routes, only: [load_action: 3]

  import WotexLabWorkbenchWeb.WorkbenchLive.SavedView,
    only: [restore_presentation: 1, retain_presentation: 3, workbench_path: 1]

  import WotexLabWorkbenchWeb.WorkbenchLive.Selection,
    only: [open_canvas_tool: 2, select_canvas_node: 2]

  import WotexLabWorkbenchWeb.WorkbenchLive.ThingOperations,
    only: [handle_thing_operation: 4, receive_observation: 4]

  alias Phoenix.LiveView.JS
  alias Plug.Conn.Query
  alias Wotex.Lab.{Error, Telemetry}

  alias WotexLabWorkbench.{
    Board,
    Canvas,
    Connections,
    Experiments,
    Formal,
    HistoryPanels,
    Insights,
    Metrics,
    Provenance,
    Room,
    Run,
    RunPresentation,
    Sessions,
    ThingReadings
  }

  alias WotexLabWorkbench.Investigation.{Answer, Broker, Disclosure}
  alias WotexLabWorkbenchWeb.Scope

  @impl Phoenix.LiveView
  def mount(_, _, socket) do
    socket =
      socket
      |> assign_new(:denied, fn -> nil end)
      |> assign(:sidebar_open, false)
      |> assign(:experiments, Experiments.all())
      |> assign(:experiment_forms, experiment_forms())
      |> assign(:runs, [])
      |> assign(:things, [])
      |> assign(:registration, nil)
      |> assign(:room_profiles, [])
      |> assign(:connection_state, Connections.new([]))
      |> assign(:connection_draft, nil)
      |> assign(:connection_room, nil)
      |> assign(:connection_editing, false)
      |> assign(:connection_error, nil)
      |> assign(:connection_focus, nil)
      |> assign(:connections_open, false)
      |> assign(:board_search_open, false)
      |> assign(:board_search_query, "")
      |> assign(:board_search_error, nil)
      |> assign(:board_search_focus, nil)
      |> assign(:board_search_result, nil)
      |> assign(:snapshot, nil)
      |> assign(:metrics, nil)
      |> assign(:history, nil)
      |> assign(:history_range, HistoryPanels.default_range())
      |> assign(:dashboard_panels, socket.assigns.scope && socket.assigns.scope.dashboard_panels)
      |> assign(:run, nil)
      |> assign(:run_view, :result)
      |> assign(:run_clock, System.monotonic_time(:millisecond))
      |> assign(:charts, [])
      |> assign(:insights, nil)
      |> assign(:canvas_readings, %{})
      |> assign(:property_errors, %{})
      |> assign(:observations, %{})
      |> assign(:thing_panel, :properties)
      |> assign(:canvas_selection, nil)
      |> assign(:board, Board.empty())
      |> assign(:board_room, nil)
      |> assign(:presentation_layout, nil)
      |> assign(:presentation_revision, nil)
      |> assign(:presentation_path, "/")
      |> assign(:active_pins, MapSet.new())
      |> assign(:pin_refresh, nil)
      |> assign(:pin_refresh_rotation, 0)
      |> assign(:metric_draft, %{metric: "nx_duration_seconds", range: "5m"})
      |> assign(:metric_result, nil)
      |> assign(:session_metric_query, limit: 2_000)
      |> assign(:metric_room, nil)
      |> assign(:selected_pin, nil)
      |> assign(:selected_experiment, "thermal")
      |> assign(:evidence_selected, false)
      |> assign(:answer, nil)
      |> assign(:island_revision, 0)
      |> assign(:island_generation, to_string(System.unique_integer([:positive, :monotonic])))
      |> assign(:island_commands, [])
      |> assign(:investigation, investigation_state())
      |> assign(:investigation_room, nil)
      |> assign(:investigation_results, [])
      |> assign(:disclosure, Disclosure.current())
      |> refresh()
      |> restore_presentation()

    if connected?(socket), do: Process.send_after(self(), :refresh_pins, 5_000)
    {:ok, socket}
  end

  @impl Phoenix.LiveView
  def handle_params(_, _, %{assigns: %{scope: nil}} = socket), do: {:noreply, socket}

  def handle_params(params, url, socket) do
    case Scope.verify(socket) do
      {:ok, scope} ->
        socket =
          socket
          |> assign(
            scope: scope,
            sidebar_open: false,
            connections_open: false,
            board_search_open: false,
            registration: nil,
            experiment_link_error: nil,
            presentation_path: workbench_path(url)
          )
          |> cancel_investigation_on_navigation()
          |> load_action(socket.assigns.live_action, params)
          |> revise_islands()

        {:noreply, socket}

      {:error, error} ->
        {:noreply, deny(socket, error)}
    end
  end

  @impl Phoenix.LiveView
  def handle_event("toggle_sidebar", _, socket) do
    case Scope.verify(socket) do
      {:ok, scope} ->
        {:noreply,
         socket
         |> assign(:scope, scope)
         |> update(:sidebar_open, &(!&1))}

      {:error, error} ->
        {:noreply, deny(socket, error)}
    end
  end

  def handle_event("open_documentation", _, socket) do
    case retain_presentation(socket, socket.assigns.board.layout, socket.assigns.canvas_selection) do
      {:ok, socket} -> {:noreply, redirect(socket, to: "/docs/start/")}
      {:error, error} -> reject_event(socket, error)
    end
  end

  def handle_event(event, _, socket) when event in ~w(open_board_search back_to_board_search) do
    case Scope.verify(socket) do
      {:ok, scope} ->
        {:noreply,
         socket
         |> assign(
           scope: scope,
           board_search_focus:
             if(event == "back_to_board_search", do: socket.assigns.board_search_result),
           board_search_error: nil
         )
         |> push_patch(to: "/things?panel=search")}

      {:error, error} ->
        {:noreply, deny(socket, error)}
    end
  end

  def handle_event(event, params, socket) when event in ~w(search_board clear_board_search) do
    case Scope.verify(socket) do
      {:ok, scope} ->
        query = if event == "clear_board_search", do: "", else: params["query"]

        if is_binary(query) and byte_size(query) <= 128 and String.valid?(query) do
          {:noreply,
           assign(socket, scope: scope, board_search_query: query, board_search_error: nil)}
        else
          {:noreply,
           assign(socket, scope: scope, board_search_error: "Search is too long or invalid")}
        end

      {:error, error} ->
        {:noreply, deny(socket, error)}
    end
  end

  def handle_event("inspect_board_result", %{"id" => id}, socket) do
    with {:ok, _} <- Scope.verify(socket),
         {:ok, socket} <- select_canvas_node(socket, id) do
      panel =
        case Enum.find(socket.assigns.things, &(Canvas.id(&1) == id)) do
          %{consumable: false} -> :sources
          _ -> :properties
        end

      {:noreply,
       assign(socket,
         canvas_selection: id,
         board_search_result: id,
         thing_panel: panel
       )}
    else
      {:error, error} ->
        reject_event(socket, error)

      :error ->
        {:noreply, assign(socket, :board_search_error, "This result is no longer on your board")}
    end
  end

  def handle_event("inspect_board_result", _, socket),
    do: handle_event("inspect_board_result", %{"id" => nil}, socket)

  def handle_event("close_board_menu", _, socket) do
    case Scope.verify(socket) do
      {:ok, scope} -> {:noreply, assign(socket, scope: scope, sidebar_open: false)}
      {:error, error} -> {:noreply, deny(socket, error)}
    end
  end

  def handle_event("open_connections", _, socket) do
    case open_canvas_tool(socket, "connections") do
      {:ok, socket} -> {:noreply, socket}
      {:error, error} -> reject_event(socket, error)
      _ -> {:noreply, socket}
    end
  end

  def handle_event("edit_connection", %{"port" => port}, socket) do
    case edit_connection(socket, port, :retain) do
      {:ok, socket} -> {:noreply, socket}
      {:error, error} -> connection_failure(socket, error)
    end
  end

  def handle_event("reload_connection", %{"port" => port}, socket) do
    case edit_connection(socket, port, :reload) do
      {:ok, socket} -> {:noreply, socket}
      {:error, error} -> connection_failure(socket, error)
    end
  end

  def handle_event("connection_list", _, socket),
    do:
      {:noreply,
       assign(socket,
         connection_editing: false,
         connection_error: nil,
         connection_focus: connection_focus(socket)
       )}

  def handle_event("cancel_connection", _, socket),
    do:
      {:noreply,
       assign(socket,
         connection_editing: false,
         connection_draft: nil,
         connection_error: nil,
         connection_focus: connection_focus(socket)
       )}

  def handle_event("change_connection", %{"connection" => raw} = params, socket) do
    raw = connection_form(raw)

    with {:ok, scope} <- Scope.verify(socket),
         true <- Connections.draft?(raw) do
      socket =
        socket
        |> assign(:scope, scope)
        |> load_connections()

      raw = connection_choice(raw, params["_target"], socket.assigns.things)

      error =
        case Connections.change(socket.assigns.connection_state, socket.assigns.things, raw) do
          {:ok, _} -> nil
          {:error, error} -> error
        end

      {:noreply, assign(socket, connection_draft: raw, connection_error: error)}
    else
      {:error, error} -> connection_failure(socket, error)
      _ -> connection_failure(socket, connection_error())
    end
  end

  def handle_event("apply_connection", %{"connection" => raw}, socket),
    do: configure_connection(socket, :apply, connection_form(raw))

  def handle_event("remove_connection", %{"value" => ""} = raw, socket)
      when map_size(raw) == 3,
      do: handle_event("remove_connection", Map.delete(raw, "value"), socket)

  def handle_event("remove_connection", %{"port" => port, "revision" => revision} = raw, socket)
      when map_size(raw) == 2,
      do: configure_connection(socket, :remove, %{"port" => port, "revision" => revision})

  def handle_event(event, _, socket)
      when event in ~w(edit_connection reload_connection change_connection apply_connection remove_connection),
      do: connection_failure(socket, connection_error())

  def handle_event("import_thing", _, socket) do
    case open_canvas_tool(socket, "add") do
      {:ok, socket} -> {:noreply, socket}
      {:error, error} -> reject_event(socket, error)
      :error -> {:noreply, socket}
    end
  end

  def handle_event("select_experiment", %{"id" => id}, socket) do
    with {:ok, scope} <- Scope.verify(socket),
         {:ok, _} <- Experiments.fetch(id) do
      {:noreply,
       socket
       |> assign(:scope, scope)
       |> push_patch(to: "/experiments?" <> Query.encode(%{"experiment" => id}))}
    else
      {:error, error} -> reject_event(socket, error)
    end
  end

  def handle_event("set_theme", %{"theme" => theme}, socket) do
    with %{token: token} <- socket.assigns.scope,
         {:ok, session} <- Sessions.put_theme(token, theme) do
      scope = %{socket.assigns.scope | theme: session.theme, room: session.room}
      {:noreply, assign(socket, :scope, scope)}
    else
      nil -> {:noreply, deny(socket, Error.new(:denied, :session, "no session scope"))}
      {:error, error} -> reject_event(socket, error)
    end
  end

  def handle_event("start_room", %{"profile" => id}, socket) do
    start_room(socket, {:start_room, id})
  end

  def handle_event("end_room", _, socket) do
    room = socket.assigns.scope.room

    with {:ok, scope} <- Scope.verify(socket),
         {:ok, session} <- Sessions.end_room(scope.token, room) do
      socket =
        socket
        |> stop_observations()
        |> cancel_investigation_on_navigation()
        |> assign(:scope, %{scope | room: session.room})
        |> refresh()
        |> revise_islands()

      {:noreply, if(is_pid(room), do: room_notice(socket, "ended"), else: socket)}
    else
      {:error, error} -> reject_event(socket, error)
    end
  end

  def handle_event("start_room", _, socket) do
    start_room(socket, :start_room)
  end

  def handle_event(event, %{"experiment_id" => id, "params" => raw}, socket)
      when event in ["edit_experiment", "run"] do
    with {:ok, scope} <- Scope.verify(socket),
         nil <- socket.assigns.experiment_link_error,
         {:ok, experiment} <- Experiments.fetch(id),
         {:ok, draft} <- experiment_draft(experiment, raw) do
      admission = Experiments.admit(experiment, draft)

      error =
        case admission do
          {:ok, _} -> nil
          {:error, error} -> error
        end

      socket =
        socket
        |> assign(:scope, scope)
        |> update(:experiment_forms, &Map.put(&1, id, %{values: draft, error: error}))
        |> clear_flash(:error)

      case {event, admission} do
        {"edit_experiment", _} ->
          {:noreply, socket}

        {"run", {:error, error}} ->
          {:noreply, error_flash(socket, error)}

        {"run", {:ok, params}} ->
          command(socket, :run, &start_experiment(&1, id, params))
      end
    else
      # An unavailable link has no active form. Ignore a late edit or submission.
      %Error{} -> {:noreply, socket}
      {:error, error} -> reject_event(socket, error)
    end
  end

  def handle_event(event, _, socket) when event in ["edit_experiment", "run"] do
    reject_event(socket, Error.new(:invalid_parameters, :admission, "run form is malformed"))
  end

  def handle_event("cancel", %{"id" => id, "review_id" => key} = params, socket)
      when map_size(params) == 2 or
             (map_size(params) == 3 and :erlang.map_get("value", params) == "") do
    review(socket, id, key, :cancel, :cancel)
  end

  def handle_event("approve", %{"run_id" => id, "review_id" => key} = params, socket)
      when map_size(params) == 6 do
    review(socket, id, key, :approve, {:approve, Map.drop(params, ["run_id", "review_id"])})
  end

  def handle_event(event, _, socket) when event in ["approve", "cancel"],
    do: reject_review(socket)

  def handle_event("read", %{"thing" => thing, "property" => property}, socket) do
    handle_thing_operation(socket, "read", thing, property)
  end

  def handle_event("observe", %{"thing" => thing, "property" => property}, socket) do
    handle_thing_operation(socket, "observe", thing, property)
  end

  def handle_event("pause_observation", %{"thing" => thing, "property" => property}, socket) do
    handle_thing_operation(socket, "pause", thing, property)
  end

  def handle_event(event, _, socket) when event in ~w(read observe pause_observation) do
    reject_event(
      socket,
      Error.new(:invalid_property_operation, :things, "Property controls changed; reopen the Thing")
    )
  end

  def handle_event("inspect_thing", %{"id" => id}, socket) do
    case select_canvas_node(assign(socket, :board_search_result, nil), id) do
      {:ok, socket} -> {:noreply, assign(socket, :thing_panel, :properties)}
      {:error, error} -> reject_event(socket, error)
      :error -> {:noreply, socket}
    end
  end

  def handle_event("close_thing", _, socket) do
    case Scope.verify(socket) do
      {:ok, scope} ->
        {:noreply,
         socket
         |> assign(scope: scope, canvas_selection: nil, board_search_result: nil)
         |> push_patch(to: "/")}

      {:error, error} ->
        {:noreply, deny(socket, error)}
    end
  end

  def handle_event("register_td", %{"thing_description" => source}, socket) do
    command(assign(socket, :registration, nil), :register, fn scope ->
      with {:ok, _} <- Room.register_td(scope.room, source) do
        {:ok, scope, {:assign, :registration, :registered}}
      end
    end)
  end

  def handle_event("query_metrics", params, socket) do
    command(socket, :query, fn scope ->
      with {:ok, filters} <- metric_filters(params, scope.session_id),
           {:ok, metrics} <- Metrics.query(filters) do
        {:ok, scope, {:session_metrics, metrics, Keyword.delete(filters, :scope)}}
      else
        {:error, :unavailable} ->
          {:error, Error.new(:unavailable, :metrics, "no measurements exist for this session")}

        {:error, error} ->
          {:error, error}
      end
    end)
  end

  def handle_event("edit_metric_query", params, socket) do
    with {:ok, scope} <- Scope.verify(socket),
         {:ok, draft} <- metric_draft(params) do
      {:noreply, assign(socket, scope: scope, metric_draft: draft, metric_result: nil)}
    else
      {:error, error} -> reject_event(socket, error)
    end
  end

  def handle_event("compose_metric", params, socket) do
    command(socket, :query, fn scope ->
      with {:ok, draft} <- metric_draft(params),
           {:ok, binding} <- room_history(scope.room),
           {:ok, result} <- HistoryPanels.load(binding, [draft.metric], draft.range) do
        result = Map.put(result, :queried_at, System.system_time(:millisecond))
        {:ok, scope, {:metric_result, result, draft, scope.room}}
      end
    end)
  end

  def handle_event("pin_metric", _, socket) do
    with {:ok, scope} <- Scope.verify(socket),
         true <- is_pid(scope.room) and scope.room == socket.assigns.metric_room,
         {:ok, board} <-
           Sessions.change_board(scope.token, scope.room, {:pin, socket.assigns.metric_result}) do
      [result] = socket.assigns.metric_result.panels
      id = "pin-#{result.id}-#{socket.assigns.metric_result.range}"

      {:noreply,
       socket
       |> assign(scope: scope, board: board)
       |> update(:active_pins, &MapSet.put(&1, id))
       |> revise_islands()
       |> push_event("wotex:board-pinned", %{kind: "metric"})
       |> push_patch(to: "/")}
    else
      false ->
        reject_event(socket, Error.new(:room_changed, :session, "Query this room before pinning"))

      {:error, error} ->
        reject_event(socket, error)
    end
  end

  def handle_event("pin_run_chart", %{"value" => ""} = params, socket) when map_size(params) == 5,
    do: handle_event("pin_run_chart", Map.delete(params, "value"), socket)

  def handle_event(
        "pin_run_chart",
        %{"run_id" => id, "index" => index, "record_digest" => digest, "query" => encoded} = params,
        socket
      )
      when map_size(params) == 4 and is_binary(index) and is_binary(encoded) and
             byte_size(encoded) <= 1024 do
    with true <- socket.assigns.run_id == id and Regex.match?(~r/\A[0-7]\z/, index),
         {:ok, query} <- Jason.decode(encoded),
         {:ok, socket} <-
           change_board(socket, {:pin_run, id, digest, String.to_integer(index), query}) do
      socket =
        socket
        |> clear_flash(:error)
        |> assign(:canvas_selection, nil)
        |> push_event("wotex:board-pinned", %{kind: "run"})
        |> push_patch(to: "/")

      {:noreply, socket}
    else
      {:error, %Error{} = error} ->
        reject_event(socket, error)

      _ ->
        reject_event(
          socket,
          Error.new(:unavailable_run_pin, :workbench, "Reopen the Run chart before pinning")
        )
    end
  end

  def handle_event("pin_run_chart", _, socket),
    do:
      reject_event(
        socket,
        Error.new(:unavailable_run_pin, :workbench, "Run pin request is malformed")
      )

  def handle_event("remove_pin", %{"value" => ""} = params, socket) when map_size(params) == 2,
    do: handle_event("remove_pin", Map.delete(params, "value"), socket)

  def handle_event("remove_pin", %{"pin_id" => id} = params, socket) when map_size(params) == 1 do
    case pin_action(socket, "pin_remove", id) do
      {:ok, socket} -> {:noreply, socket}
      {:error, error} -> reject_event(socket, error)
    end
  end

  def handle_event("remove_pin", _, socket),
    do: reject_event(socket, Error.new(:invalid_pin, :workbench, "Pin request is malformed"))

  def handle_event("rename_pin", %{"pin_id" => id, "title" => title}, socket) do
    case change_board(socket, {:rename, id, title}) do
      {:ok, socket} -> {:noreply, socket}
      {:error, error} -> reject_event(socket, error)
    end
  end

  def handle_event("load_history", %{"range" => range}, socket) do
    command(socket, :query, fn scope ->
      with {:ok, binding} <- room_history(scope.room),
           {:ok, history} <-
             HistoryPanels.load(binding, socket.assigns.dashboard_panels, range) do
        {:ok, scope, {:history, history}}
      end
    end)
  end

  def handle_event("load_history", _, socket) do
    reject_event(socket, Error.new(:invalid_range, :metrics, "history range is not admitted"))
  end

  def handle_event("save_dashboard", %{"panels" => panel_ids}, socket) do
    with %{token: token} <- socket.assigns.scope,
         {:ok, session} <- Sessions.put_dashboard(token, panel_ids) do
      scope = %{socket.assigns.scope | dashboard_panels: session.dashboard_panels}

      {:noreply,
       socket
       |> assign(:scope, scope)
       |> assign(:dashboard_panels, session.dashboard_panels)
       |> assign(:history, nil)
       |> put_flash(:info, "Dashboard arrangement saved for this session.")
       |> push_patch(to: dashboard_path(session.dashboard_panels))}
    else
      nil -> {:noreply, deny(socket, Error.new(:denied, :session, "no session scope"))}
      {:error, error} -> reject_event(socket, error)
    end
  end

  def handle_event("save_dashboard", _, socket) do
    reject_event(socket, Error.new(:invalid_panels, :metrics, "select 1–16 metric panels"))
  end

  def handle_event("export_dataset", _, socket) do
    command(socket, :export, fn scope ->
      query = Keyword.put(socket.assigns.session_metric_query, :scope, scope.session_id)

      with {:ok, dataset} <- Room.export_dataset(scope.room, query),
           do: {:ok, scope, {:dataset, dataset}}
    end)
  end

  def handle_event("inspect_run", params, socket) do
    command(socket, :query, fn scope ->
      with id when is_binary(id) <- socket.assigns[:run_id],
           {:ok, run} <- Room.fetch_run(scope.room, id),
           {:ok, insights} <- Insights.analyze(run, params) do
        {:ok, scope, {:analysis_applied, insights}}
      else
        {:error, error} -> {:error, error}
        _ -> {:error, Error.new(:unknown_run, :analytics, "no run selected in this session")}
      end
    end)
  end

  def handle_event("verify", %{"property" => property, "variant" => variant}, socket) do
    command(socket, :verify, fn scope ->
      with {:ok, property, variant} <- Formal.admit(property, variant),
           {:ok, _} <- Room.verify(scope.room, property, variant) do
        {:ok, scope, nil}
      else
        {:error, :unsupported} ->
          {:error, Error.new(:unsupported, :formal, "no verified Maude engine is configured")}

        {:error, error} ->
          {:error, error}
      end
    end)
  end

  def handle_event("ask", _, %{assigns: %{investigation: %{state: :running}}} = socket),
    do: {:noreply, socket}

  def handle_event("ask", %{"prompt" => prompt}, socket) do
    socket = if valid_prompt?(prompt), do: put_prompt(socket, prompt), else: socket

    with :ok <- admit_prompt(prompt),
         {:ok, scope} <- Scope.verify(socket),
         true <- is_pid(scope.room) and Process.alive?(scope.room),
         :ok <- investigation_available(),
         {:ok, scope} <- Scope.admit(socket, :ask),
         {:ok, current, baseline} <- investigation_context(socket, scope),
         {:ok, request} <-
           Broker.ask(prompt, run: current, baseline: baseline, room: scope.room) do
      investigation = %{state: :running, request: request, prompt: prompt}

      {:noreply,
       socket
       |> assign(:scope, scope)
       |> assign(:answer, nil)
       |> assign(:investigation_room, scope.room)
       |> assign(:investigation_results, [])
       |> assign(:investigation, investigation)}
    else
      false ->
        {:noreply, error_flash(socket, Error.new(:no_room, :session, "room is unavailable"))}

      {:error, %Error{} = error} ->
        reject_event(socket, error)

      {:error, reason} ->
        {:noreply, investigation_failure(socket, reason)}
    end
  end

  def handle_event("ask", _, socket) do
    {:noreply, investigation_failure(socket, :invalid_prompt)}
  end

  def handle_event("edit_prompt", %{"prompt" => prompt}, socket) do
    with {:ok, scope} <- Scope.verify(socket),
         true <- valid_prompt?(prompt) and socket.assigns.investigation.state != :running do
      state = investigation_state()

      {:noreply,
       socket
       |> assign(:scope, scope)
       |> assign(:investigation, %{state | prompt: prompt})}
    else
      {:error, error} -> reject_event(socket, error)
      _ -> {:noreply, socket}
    end
  end

  def handle_event("edit_prompt", _, socket), do: {:noreply, socket}

  def handle_event("pin_investigation_metric", %{"index" => index}, socket) do
    with {:ok, scope} <- Scope.verify(socket),
         true <- scope.room != nil and scope.room == socket.assigns.investigation_room,
         true <- is_binary(index) and index in ~w(0 1 2 3 4 5 6 7),
         history when is_map(history) <-
           Enum.at(socket.assigns.investigation_results, String.to_integer(index)),
         {:ok, board} <- Sessions.change_board(scope.token, scope.room, {:pin, history}) do
      [panel] = history.panels
      id = "pin-#{panel.id}-#{history.range}"

      {:noreply,
       socket
       |> assign(scope: scope, board: board)
       |> update(:active_pins, &MapSet.put(&1, id))
       |> revise_islands()
       |> push_event("wotex:board-pinned", %{kind: "metric"})
       |> push_patch(to: "/")}
    else
      {:error, error} ->
        reject_event(socket, error)

      _ ->
        reject_event(
          socket,
          Error.new(:unknown_pin_result, :metrics, "Choose a recorded result from this room")
        )
    end
  end

  def handle_event("pin_investigation_metric", _, socket),
    do:
      reject_event(
        socket,
        Error.new(:unknown_pin_result, :metrics, "Choose a recorded result from this room")
      )

  def handle_event("cancel_investigation", _, socket) do
    with {:ok, scope} <- Scope.admit(socket, :ask),
         %{state: :running, request: request} <- socket.assigns.investigation,
         :ok <- Broker.cancel(request) do
      {:noreply, assign(socket, :scope, scope)}
    else
      {:error, %Error{} = error} -> {:noreply, error_flash(socket, error)}
      {:error, reason} -> {:noreply, investigation_failure(socket, reason)}
      _ -> {:noreply, investigation_failure(socket, :unknown_investigation)}
    end
  end

  def handle_event("wotex:island:" <> event, payload, socket) do
    cond do
      String.ends_with?(event, ":resync") ->
        instance_id = String.trim_trailing(event, ":resync")
        resync_island(socket, instance_id)

      String.ends_with?(event, ":event") ->
        instance_id = String.trim_trailing(event, ":event")
        admit_island_event(socket, instance_id, payload)

      true ->
        {:reply, %{"status" => "rejected"}, socket}
    end
  end

  @impl Phoenix.LiveView
  def handle_info({:wotex_runtime, id, event}, socket) do
    case Enum.find(socket.assigns.observations, fn {_, watch} -> watch.id == id end) do
      {key, watch} -> receive_observation(socket, key, watch, event)
      _ -> {:noreply, socket}
    end
  end

  def handle_info({:DOWN, monitor, :process, _, _}, socket) do
    case Enum.find(socket.assigns.observations, fn {_, watch} -> watch.monitor == monitor end) do
      {key, watch} ->
        receive_observation(socket, key, watch, {:status, :transport_down})

      _ ->
        {:noreply, socket}
    end
  end

  def handle_info(
        {:investigation, request, result},
        %{assigns: %{investigation: %{state: :running, request: request}}} = socket
      ) do
    with {:ok, scope} <- Scope.verify(socket),
         true <- scope.room == socket.assigns.investigation_room do
      results = investigation_results(result)

      answer =
        result
        |> Answer.from_result(provider_status())
        |> link_metric_sources(results)

      investigation = %{state: :idle, request: nil, prompt: socket.assigns.investigation.prompt}

      {:noreply,
       assign(socket,
         scope: scope,
         answer: answer,
         investigation: investigation,
         investigation_results: results
       )}
    else
      {:error, error} -> reject_event(socket, error)
      _ -> {:noreply, cancel_investigation_on_navigation(socket)}
    end
  end

  def handle_info(:refresh_pins, %{assigns: %{scope: nil}} = socket), do: {:noreply, socket}

  def handle_info(:refresh_pins, socket) do
    Process.send_after(self(), :refresh_pins, 5_000)

    case Scope.verify(socket) do
      {:ok, scope} ->
        before =
          {socket.assigns.board, socket.assigns.active_pins, socket.assigns.canvas_readings,
           socket.assigns.connection_state, socket.assigns.runs}

        socket =
          socket
          |> assign(:scope, scope)
          |> load_board()
          |> load_connections()
          |> refresh_run_state()
          |> update(
            :canvas_readings,
            &ThingReadings.expire(&1, System.monotonic_time(:millisecond))
          )

        socket =
          if Enum.any?(socket.assigns.things, &get_in(&1, [:stats, :samples])),
            do:
              WotexLabWorkbenchWeb.WorkbenchLive.Observations.refresh_thing_stats(
                socket,
                scope.room
              ),
            else: socket

        socket =
          if socket.assigns.live_action == :run and socket.assigns.run_view == :review,
            do: assign(socket, :run_clock, System.monotonic_time(:millisecond)),
            else: socket

        socket =
          if before ==
               {socket.assigns.board, socket.assigns.active_pins, socket.assigns.canvas_readings,
                socket.assigns.connection_state, socket.assigns.runs},
             do: socket,
             else: revise_islands(socket)

        pins =
          Enum.filter(socket.assigns.board.pins, &MapSet.member?(socket.assigns.active_pins, &1.id))

        {:noreply, start_pin_refresh(socket, pins)}

      {:error, error} ->
        {:noreply, deny(socket, error)}
    end
  end

  def handle_info(_, socket), do: {:noreply, socket}

  @impl Phoenix.LiveView
  def handle_async(:pin_refresh, {:ok, histories}, socket) do
    %{room: room, requested: requested} = socket.assigns.pin_refresh
    socket = assign(socket, :pin_refresh, nil)

    with {:ok, scope} <- Scope.verify(socket),
         true <- scope.room == room,
         {:ok, board} <- Sessions.change_board(scope.token, scope.room, {:refresh, histories}) do
      {:noreply,
       socket
       |> assign(scope: scope, board: board)
       |> revise_islands()
       |> report_pin_refresh(requested)}
    else
      false -> {:noreply, assign(socket, active_pins: MapSet.new())}
      {:error, error} -> reject_event(socket, error)
    end
  end

  def handle_async(:pin_refresh, {:exit, _}, socket),
    do:
      reject_event(
        assign(socket, :pin_refresh, nil),
        Error.new(:history_unavailable, :metrics, "Refresh failed; previous data retained")
      )

  @impl Phoenix.LiveView
  def render(assigns) do
    ~H"""
    <%= if @scope do %>
      <.shell
        theme={@scope.theme}
        sidebar_open={@sidebar_open}
        current={nav_item(@live_action)}
        canvas={true}
      >
        <:context><.context_header items={context(@scope, @run)} /></:context>
        <:actions>
          <button id="wl-board-search" type="button" phx-click="open_board_search">
            <img class="wl-menu-icon" src="/icons/search.svg" alt="" width="16" height="16" />
            <span>Search board</span><kbd>⌘ / Ctrl K</kbd>
          </button>
          <button
            :for={profile <- @room_profiles}
            :if={is_nil(@scope.room) && profile.id != "loopback"}
            type="button"
            phx-click="start_room"
            phx-value-profile={profile.id}
            disabled={!profile.available}
          >
            Start {profile.title}
          </button>
          <button :if={@scope.room} id="wl-end-room" type="button" phx-click="end_room">End room</button>
          <button type="button" phx-click="open_connections">Connections</button>
          <button type="button" phx-click="import_thing">Add Thing Description</button>
          <.link navigate="/rehearsal" class="wl-nav-link">Rehearse a change</.link>
          <.link :if={@scope.room} patch="/evidence" class="wl-nav-link">Session report</.link>
        </:actions>
        <div :if={Phoenix.Flash.get(@flash, :info)} class="wl-flash" role="status">
          {Phoenix.Flash.get(@flash, :info)}
        </div>
        <div :if={Phoenix.Flash.get(@flash, :dataset)} class="wl-flash">
          {Phoenix.Flash.get(@flash, :dataset)}
        </div>
        <div :if={Phoenix.Flash.get(@flash, :error)} class="wl-flash wl-flash-error" role="alert">
          {Phoenix.Flash.get(@flash, :error)}
        </div>
        <h1 class="wl-sr-only">Lab room</h1>
        <span
          id="wl-room-status"
          role="status"
          aria-atomic="true"
          class="wl-sr-only"
          phx-hook="WotexRoomNotice"
          phx-update="ignore"
        ></span>
        <span
          id="wl-pin-status"
          role="status"
          aria-atomic="true"
          class="wl-sr-only"
          phx-hook="WotexPinNotice"
          phx-update="ignore"
        ></span>
        <div id="wl-workspace" class="wl-things-workspace">
          <.canvas_view
            things={@things}
            runs={@runs}
            readings={@canvas_readings}
            selection={@canvas_selection}
            connections={@connection_state}
            board={@board}
            active_pins={@active_pins}
            session_id={@scope.session_id}
            island_revision={@island_revision}
            island_generation={@island_generation}
            empty={
              is_nil(@scope.room) && @live_action in [:workbench, :things] &&
                @canvas_selection != "import" && !@connections_open && !@board_search_open
            }
          />
          <%= case @live_action do %>
            <% :experiments -> %>
              <.tool_panel
                id="wl-experiments-panel"
                title="Experiments"
                menu_open={@sidebar_open}
                back_event={if @board_search_result == "process-smart-room", do: "back_to_board_search"}
                return_label="Back to search"
                restore_canvas_focus={@board_search_result != "process-smart-room"}
              >
                <.experiments_view
                  experiments={@experiments}
                  selected={@selected_experiment}
                  link_error={@experiment_link_error}
                  forms={@experiment_forms}
                  runs={@runs}
                  room={@scope.room}
                />
              </.tool_panel>
            <% :run -> %>
              <.tool_panel
                id={if @run, do: "wl-run-panel-#{@run.id}", else: "wl-run-panel"}
                title={RunPresentation.title(@run, @run_view)}
                run_view={@run && @run_view}
                menu_open={@sidebar_open}
                return_path={
                  if @run && @run_view != :result,
                    do: RunPresentation.path(@run, :result),
                    else: experiment_path(@run)
                }
                return_label={run_return_label(@run, @run_view)}
              >
                <.run_view
                  run={@run}
                  view={@run_view}
                  now={@run_clock}
                  charts={@charts}
                  insights={@insights}
                  investigation={@investigation}
                  answer={@answer}
                  disclosure={@disclosure}
                  session_id={@scope.session_id}
                  island_revision={@island_revision}
                />
                <.investigation_metrics results={@investigation_results} />
              </.tool_panel>
            <% :things -> %>
              <%= cond do %>
                <% @board_search_open -> %>
                  <.tool_panel
                    id="wl-board-search-panel"
                    title="Search board"
                    menu_open={@sidebar_open}
                    restore_canvas_focus={false}
                    autofocus={false}
                  >
                    <.board_search
                      things={@things}
                      runs={@runs}
                      readings={@canvas_readings}
                      connections={@connection_state}
                      board={@board}
                      query={@board_search_query}
                      error={@board_search_error}
                      focus_id={@board_search_focus}
                    />
                  </.tool_panel>
                <% @connections_open -> %>
                  <.tool_panel
                    id="wl-connections-panel"
                    title={
                      if @connection_editing && @connection_draft,
                        do: Connections.title(@connection_draft["port"]),
                        else: "Connections"
                    }
                    menu_open={@sidebar_open}
                    back_event={if @connection_editing, do: "connection_list"}
                    return_label="Back to connections"
                  >
                    <.connections_view
                      room={@scope.room}
                      model={@connection_state}
                      things={@things}
                      readings={@canvas_readings}
                      observations={@observations}
                      draft={if @connection_editing, do: @connection_draft}
                      error={@connection_error}
                      focus_port={@connection_focus}
                    />
                  </.tool_panel>
                <% true -> %>
                  <.things_view
                    registration={@registration}
                    things={@things}
                    room={@scope.room}
                    readings={@canvas_readings}
                    errors={@property_errors}
                    selection={@canvas_selection}
                    observations={@observations}
                    panel={@thing_panel}
                    menu_open={@sidebar_open}
                    search_return={
                      not is_nil(@board_search_result) && @board_search_result == @canvas_selection
                    }
                  />
              <% end %>
            <% :metrics -> %>
              <.tool_panel
                id="wl-metrics-panel"
                title={if run_pin?(@board, @selected_pin), do: "Pinned result", else: "Metrics"}
                menu_open={@sidebar_open}
                back_event={
                  if @selected_pin && @selected_pin == @board_search_result, do: "back_to_board_search"
                }
                return_label="Back to search"
                restore_canvas_focus={is_nil(@selected_pin) || @selected_pin != @board_search_result}
              >
                <div :if={is_nil(@selected_pin)} class="wl-stack">
                  <.prompt_composer
                    title="Ask"
                    compact
                    allow_draft
                    change_event="edit_prompt"
                    value={@investigation.prompt}
                    running={@investigation.state == :running}
                    disabled={@investigation.state != :idle or is_nil(@scope.room)}
                    reason={metrics_prompt_reason(@investigation, @scope.room)}
                    disclosure={@disclosure}
                  />
                  <.answer_block :if={@answer} answer={@answer} compact />
                  <.investigation_metrics results={@investigation_results} />
                </div>
                <details
                  :if={is_nil(@selected_pin)}
                  id="metric-query-builder"
                  class="wl-disclosure"
                  phx-mounted={JS.ignore_attributes("open")}
                  open={
                    @investigation.state == :disabled or @metric_result != nil or is_nil(@scope.room)
                  }
                >
                  <summary>Build query</summary>
                  <.metric_composer
                    room={@scope.room}
                    draft={@metric_draft}
                    result={@metric_result}
                    pin={nil}
                    selected_pin={nil}
                  />
                </details>
                <.metric_composer
                  :if={@selected_pin && !run_pin?(@board, @selected_pin)}
                  room={@scope.room}
                  draft={@metric_draft}
                  result={@metric_result}
                  pin={selected_pin(@board, @selected_pin)}
                  selected_pin={@selected_pin}
                />
                <.run_pin
                  :if={run_pin?(@board, @selected_pin)}
                  pin={selected_pin(@board, @selected_pin)}
                />
                <details
                  :if={is_nil(@selected_pin)}
                  id="wl-session-measurements"
                  class="wl-disclosure"
                  phx-mounted={JS.ignore_attributes("open")}
                >
                  <summary>Session measurements</summary>
                  <.metrics_view
                    metrics={@metrics}
                    history={@history}
                    history_range={@history_range}
                    room={@scope.room}
                    dashboard_panels={@dashboard_panels}
                    session_id={@scope.session_id}
                    query={@session_metric_query}
                    island_revision={@island_revision}
                    island_generation={@island_generation}
                  />
                </details>
              </.tool_panel>
            <% :evidence -> %>
              <.tool_panel
                id="wl-evidence-panel"
                title={if @evidence_selected, do: "Sources", else: "Session report"}
                menu_open={@sidebar_open}
                return_path={if @run, do: "/runs/#{@run.id}", else: "/"}
                return_label="Back to run"
              >
                <.evidence_view
                  snapshot={@snapshot}
                  room={@scope.room}
                  answer={@answer}
                  investigation={@investigation}
                  disclosure={@disclosure}
                  subject={@run}
                  selected={@evidence_selected}
                />
                <.investigation_metrics results={@investigation_results} />
              </.tool_panel>
            <% _ -> %>
          <% end %>
        </div>
      </.shell>
    <% else %>
      <div
        class="wotex-lab wl-denied"
        data-wotex-design-system
        data-wotex-theme="system"
      >
        <.error_state
          title="Session denied"
          code={@denied || "denied"}
          message="Open a fresh bounded session to continue."
        >
          <:action><a class="wl-button wl-button-primary" href="/session/new">New session</a></:action>
        </.error_state>
      </div>
    <% end %>
    """
  end

  defp run_return_label(nil, _), do: "Back to experiments"

  defp run_return_label(_, :result), do: "Back to experiment"

  defp run_return_label(_, _), do: "Back to result"

  defp experiment_path(%Run{experiment: id}),
    do: "/experiments?" <> Query.encode(%{"experiment" => id})

  defp experiment_path(_), do: "/experiments"

  defp dashboard_path(panel_ids) do
    "/metrics?" <> Query.encode(%{"panels" => panel_ids, "selection" => "custom"})
  end

  defp metric_filters(params, scope) do
    with {:ok, component} <- known(params["component"], Telemetry.components()),
         {:ok, operation} <- known(params["operation"], Telemetry.operations()) do
      {:ok,
       [scope: scope, component: component, operation: operation, limit: 2_000]
       |> Enum.reject(fn {_, value} -> is_nil(value) end)}
    end
  end

  defp known(value, _) when value in [nil, ""], do: {:ok, nil}

  defp known(value, allowed) when is_binary(value) do
    case Enum.find(allowed, &(Atom.to_string(&1) == value)) do
      nil -> {:error, Error.new(:invalid_filter, :metrics, "metric filter is not admitted")}
      atom -> {:ok, atom}
    end
  end

  defp known(_, _),
    do: {:error, Error.new(:invalid_filter, :metrics, "metric filter is not admitted")}

  defp context(_, %Run{} = run) do
    [
      {"run", run.id},
      {"source", run.source_mode},
      {"backend", run.backend},
      {"state", Run.state_text(run)}
    ]
  end

  defp context(scope, nil),
    do: [
      {"session", scope.session_id},
      {"source", Provenance.source_mode()},
      {"backend", "none"},
      {"state", if(scope.room, do: "ready", else: "no room")}
    ]

  defp nav_item(:run), do: :experiments

  defp nav_item(action) when action in [:things, :evidence], do: :workbench

  defp nav_item(action), do: action
end
