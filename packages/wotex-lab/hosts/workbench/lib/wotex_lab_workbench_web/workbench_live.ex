defmodule WotexLabWorkbenchWeb.WorkbenchLive do
  @moduledoc """
  The single scoped LiveView for experiments, runs, Things, metrics and evidence.

  Mounting and reconnecting only read existing state. Every event revalidates
  the signed session, and commands that need a room use the session registry's
  closed admission list. Running an experiment, approving an Action, exporting
  a dataset and asking for formal evidence are separate server commands.

  Experiment drafts are bounded and retained across patches, validation errors
  and an admitted documentation round trip. Change and form-recovery events validate
  without allocating a room or running an experiment.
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

  alias Phoenix.LiveView.JS
  alias Plug.Conn.Query
  alias Wotex.Lab.{Error, Telemetry}

  alias WotexLabWorkbench.{
    Board,
    BoardHistory,
    Canvas,
    Connections,
    Experiments,
    Formal,
    HistoryPanels,
    Insights,
    Metrics,
    Observability.Panels,
    Provenance,
    Room,
    Run,
    RunPresentation,
    Sessions,
    ThingProperties,
    ThingReadings
  }

  alias WotexLabWorkbench.Investigation.{Answer, Broker, Disclosure, Provider, RunContext}

  alias WotexLabWorkbenchWeb.{Islands, Scope}

  @parameter_bytes 32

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

  defp experiment_forms do
    Map.new(Experiments.all(), fn experiment ->
      {experiment.id, %{values: Experiments.defaults(experiment), error: nil}}
    end)
  end

  defp experiment_draft(experiment, raw) when is_map(raw) and not is_struct(raw) do
    defaults = Experiments.defaults(experiment)

    if map_size(raw) <= 2 * map_size(defaults) and
         Enum.all?(raw, &draft_entry?(&1, defaults, raw)) do
      {:ok, Map.merge(defaults, Map.take(raw, Map.keys(defaults)))}
    else
      malformed_experiment_draft()
    end
  end

  defp experiment_draft(_, _), do: malformed_experiment_draft()

  defp draft_entry?({"_unused_" <> name, ""}, defaults, raw),
    do: Map.has_key?(defaults, name) and Map.has_key?(raw, name)

  defp draft_entry?({name, value}, defaults, _),
    do:
      Map.has_key?(defaults, name) and is_binary(value) and
        byte_size(value) <= @parameter_bytes and String.valid?(value)

  defp malformed_experiment_draft do
    {:error,
     Error.new(:invalid_parameters, :admission, "run form requires bounded parameter strings")}
  end

  defp start_experiment(scope, id, params) do
    with {:ok, run} <- Room.start_run(scope.room, id, params) do
      {:ok, scope, {:navigate, "/runs/#{run.id}"}}
    end
  end

  defp review(
         %{
           assigns: %{
             live_action: :run,
             run_view: view,
             run: %Run{id: id, status: :awaiting_approval, review_id: key}
           }
         } = socket,
         id,
         key,
         action,
         operation
       )
       when is_binary(key) and (view == :review or (view == :result and action == :cancel)) do
    command(socket, action, fn scope ->
      with {:ok, _} <- Room.review(scope.room, id, key, operation), do: {:ok, scope, nil}
    end)
  end

  defp review(socket, _, _, _, _), do: reject_review(socket)

  defp reject_review(socket),
    do: reject_event(socket, Error.new(:review_mismatch, :room, "Reopen the current Action review"))

  defp start_room(socket, command) do
    effect = if is_nil(socket.assigns.scope.room), do: :room_started
    command(socket, command, fn scope -> {:ok, scope, effect} end)
  end

  defp room_notice(socket, state) do
    socket
    |> assign(:sidebar_open, false)
    |> push_event("wotex:room-changed", %{state: state})
  end

  defp command(socket, command, fun) do
    with {:ok, scope} <- Scope.admit(socket, command),
         true <- is_pid(scope.room) and Process.alive?(scope.room),
         {:ok, scope, effect} <- fun.(scope) do
      socket =
        if socket.assigns.scope.room == scope.room do
          socket
        else
          socket
          |> stop_observations()
          |> assign(canvas_readings: %{}, property_errors: %{}, insights: nil)
        end

      socket =
        socket
        |> assign(:scope, scope)
        |> refresh()
        |> apply_effect(effect)
        |> revise_islands()

      {:noreply, socket}
    else
      false -> {:noreply, error_flash(socket, Error.new(:no_room, :session, "room is unavailable"))}
      {:error, error} -> reject_event(socket, error)
    end
  end

  defp handle_thing_operation(socket, operation, thing, property) do
    case thing_operation(socket, operation, thing, property) do
      {:ok, socket} -> {:noreply, revise_islands(socket)}
      {:error, error} -> {:noreply, property_failure(socket, operation, thing, property, error)}
    end
  end

  defp thing_operation(socket, operation, key, name) do
    with {:ok, scope} <- Scope.verify(socket),
         true <- is_pid(scope.room) and Process.alive?(scope.room),
         %{} = thing <- Enum.find(socket.assigns.things, &(&1.key == key)),
         %{} = property <- Enum.find(ThingProperties.rows(thing), &(&1.name == name)),
         true <-
           (operation == "read" and property.readable) or
             (operation in ~w(observe pause) and property.observable),
         {:ok, socket} <-
           perform_thing_operation(assign(socket, :scope, scope), operation, key, name) do
      socket =
        socket
        |> update(:property_errors, &Map.delete(&1, {key, name}))
        |> announce_read(operation, key, property, nil)

      {:ok, socket}
    else
      {:error, error} ->
        {:error, error}

      _ ->
        {:error,
         Error.new(:unsupported_property_operation, :things, "Property operation is unavailable")}
    end
  end

  defp announce_read(socket, "read", key, %{readable: true} = property, failure) do
    outcome =
      if failure do
        property_error_text(failure)
      else
        reading = ThingReadings.get(socket.assigns.canvas_readings, key, property.name)
        String.trim_trailing("#{inspect(reading.value)} #{property.unit}")
      end

    push_event(socket, "wotex:property-read:read-#{key}-#{property.name}", %{
      message: "Last read of #{property.name}. #{outcome}"
    })
  end

  defp announce_read(socket, _, _, _, _), do: socket

  defp property_failure(socket, operation, key, name, %{code: code} = error)
       when operation in ~w(read observe pause) and is_atom(code) do
    with {:ok, scope} <- Scope.verify(socket),
         true <- is_pid(scope.room) and scope.room == socket.assigns.board_room,
         %{} = thing <- Enum.find(socket.assigns.things, &(&1.key == key)),
         %{} = property <- Enum.find(ThingProperties.rows(thing), &(&1.name == name)) do
      failure = %{operation: operation, code: code}

      socket =
        socket
        |> assign(:scope, scope)
        |> refresh_thing_stats(scope.room)
        |> update(:property_errors, &Map.put(&1, {key, name}, failure))
        |> announce_read(operation, key, property, failure)

      if socket.assigns.live_action == :things and
           socket.assigns.canvas_selection == Canvas.id(thing) and
           not socket.assigns.board_search_open and not socket.assigns.connections_open do
        socket
      else
        case select_canvas_node(socket, Canvas.id(thing)) do
          {:ok, socket} -> socket
          _ -> error_flash(socket, error)
        end
      end
    else
      {:error, denied} -> deny(socket, denied)
      _ -> error_flash(socket, error)
    end
  end

  defp property_failure(socket, _, _, _, error) do
    case Scope.verify(socket) do
      {:ok, scope} -> error_flash(assign(socket, :scope, scope), error)
      {:error, denied} -> deny(socket, denied)
    end
  end

  defp load_connections(%{assigns: %{scope: %{room: room}}} = socket) when is_pid(room) do
    if Process.alive?(room) do
      model = safe(fn -> Room.connections(room) end, socket.assigns.connection_state)
      assign(socket, :connection_state, model)
    else
      assign(socket, :connection_state, Connections.new([]))
    end
  end

  defp load_connections(socket), do: assign(socket, :connection_state, Connections.new([]))

  defp edit_connection(socket, port, mode) do
    with {:ok, scope} <- Scope.verify(socket),
         true <- is_pid(scope.room) and Process.alive?(scope.room) do
      socket =
        socket
        |> assign(:scope, scope)
        |> refresh()

      existing = socket.assigns.connection_draft

      retain? =
        (mode == :retain and socket.assigns.connection_room == scope.room and existing) &&
          existing["port"] == port

      with {:ok, draft} <-
             if(retain?,
               do: {:ok, existing},
               else: Connections.draft(socket.assigns.connection_state, socket.assigns.things, port)
             ) do
        error =
          case Connections.change(socket.assigns.connection_state, socket.assigns.things, draft) do
            {:ok, _} -> nil
            {:error, error} -> error
          end

        {:ok,
         socket
         |> assign(
           connection_draft: draft,
           connection_room: scope.room,
           connection_editing: true,
           connection_error: error,
           connections_open: true,
           sidebar_open: false
         )
         |> push_patch(to: "/things?panel=connections")}
      end
    else
      {:error, error} -> {:error, error}
      _ -> {:error, Error.new(:no_room, :connections, "Start a room first")}
    end
  end

  defp connection_form(raw) when is_map(raw) and not is_struct(raw) do
    fields = Map.new(~w(affordance port revision thing), &{&1, true})

    if map_size(raw) <= 8 and Enum.all?(raw, &draft_entry?(&1, fields, raw)),
      do: Map.take(raw, Map.keys(fields)),
      else: raw
  end

  defp connection_form(raw), do: raw

  defp connection_choice(raw, ["connection", "thing"], things) do
    options = Enum.filter(Connections.options(things, raw["port"]), &(&1.thing == raw["thing"]))

    case Enum.find(options, &(&1.affordance == raw["affordance"])) || List.first(options) do
      nil -> raw
      option -> Map.put(raw, "affordance", option.affordance)
    end
  end

  defp connection_choice(raw, _, _), do: raw

  defp configure_connection(socket, operation, raw) do
    socket =
      if operation == :apply and Connections.draft?(raw),
        do: assign(socket, :connection_draft, raw),
        else: socket

    initial =
      case operation do
        :apply -> Connections.change(socket.assigns.connection_state, socket.assigns.things, raw)
        :remove -> Connections.remove(socket.assigns.connection_state, raw)
      end

    with {:ok, _} <- initial,
         {:ok, scope} <- Scope.admit(socket, :configure),
         true <- is_pid(scope.room) and Process.alive?(scope.room),
         true <- scope.room == socket.assigns.connection_room,
         {:ok, _} <- Room.configure_connection(scope.room, operation, raw) do
      {:noreply,
       socket
       |> assign(
         scope: scope,
         connection_draft: nil,
         connection_editing: false,
         connection_error: nil,
         connection_focus: raw["port"]
       )
       |> refresh()
       |> revise_islands()
       |> put_flash(
         :info,
         if(operation == :remove, do: "Connection removed", else: "Connection applied")
       )}
    else
      {:error, error} ->
        connection_failure(socket, error)

      _ ->
        connection_failure(
          socket,
          Error.new(:room_changed, :connections, "Room changed. Reopen the connection")
        )
    end
  end

  defp connection_failure(socket, error) do
    case Scope.verify(socket) do
      {:ok, scope} ->
        {:noreply,
         socket
         |> assign(scope: scope, connection_error: error)
         |> load_connections()}

      {:error, denied} ->
        {:noreply, deny(socket, denied)}
    end
  end

  defp connection_error,
    do: Error.new(:invalid_connection, :connections, "Connection parameters are malformed")

  defp connection_focus(%{assigns: %{connection_draft: %{"port" => port}}}), do: port
  defp connection_focus(_), do: nil

  defp perform_thing_operation(socket, "read", key, name) do
    with {:ok, scope} <- Scope.admit(socket, :read),
         {:ok, result} <- Room.read_property(scope.room, key, name),
         {:ok, result} <- admit_reading(result) do
      state =
        if Map.has_key?(socket.assigns.observations, key <> "/" <> name), do: :waiting, else: :read

      {:ok,
       socket
       |> refresh()
       |> update(:canvas_readings, &ThingReadings.put(&1, receipt(result, state)))}
    end
  end

  defp perform_thing_operation(socket, "observe", key, name) do
    identity = key <> "/" <> name

    if Map.has_key?(socket.assigns.observations, identity) do
      {:ok, socket}
    else
      with {:ok, scope} <- Scope.admit(socket, :observe),
           {:ok, watch} <- Room.observe_property(scope.room, key, name, self()) do
        with {:ok, result} <- Room.read_property(scope.room, key, name),
             {:ok, result} <- admit_reading(result) do
          watch = Map.merge(watch, %{monitor: Process.monitor(watch.pid), room: scope.room})

          {:ok,
           socket
           |> refresh()
           |> update(:observations, &Map.put(&1, identity, watch))
           |> update(:canvas_readings, &ThingReadings.put(&1, receipt(result, :waiting)))}
        else
          {:error, error} ->
            Wotex.Runtime.Subscription.stop(watch.pid)
            {:error, error}
        end
      end
    end
  end

  defp perform_thing_operation(socket, "pause", key, name),
    do: {:ok, finish_observation(socket, key <> "/" <> name, :paused)}

  defp admit_reading(%{value: value} = result)
       when is_number(value) and value >= -1.0e100 and value <= 1.0e100, do: {:ok, result}

  defp admit_reading(_),
    do:
      {:error,
       Error.new(
         :invalid_property_reading,
         :things,
         "Reference Property requires a bounded numeric value"
       )}

  defp receipt(result, state) do
    Map.merge(result, %{
      state: state,
      read_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      received_ms: System.monotonic_time(:millisecond)
    })
  end

  defp receive_observation(socket, key, watch, event) do
    with {:ok, scope} <- Scope.verify(socket),
         true <- scope.room == watch.room do
      socket = assign(socket, :scope, scope)

      socket =
        case event do
          {:ok, value, _} when is_number(value) and value >= -1.0e100 and value <= 1.0e100 ->
            reading =
              receipt(
                %{
                  thing: watch.thing,
                  property: watch.property,
                  value: value,
                  status: :ok,
                  source: :observation
                },
                :live
              )

            update(socket, :canvas_readings, &ThingReadings.put(&1, reading))

          {:status, :reconnected} ->
            socket

          {:status, _} ->
            finish_observation(socket, key, :disconnected)

          _ ->
            finish_observation(socket, key, :error)
        end

      socket = refresh_thing_stats(socket, watch.room)
      {:noreply, revise_islands(socket)}
    else
      {:error, error} ->
        {:noreply, deny(socket, error)}

      _ ->
        socket =
          socket
          |> stop_observations()
          |> refresh()

        {:noreply, revise_islands(socket)}
    end
  end

  defp finish_observation(socket, key, state) do
    {watch, observations} = Map.pop(socket.assigns.observations, key)

    if watch do
      Process.demonitor(watch.monitor, [:flush])
      Wotex.Runtime.Subscription.stop(watch.pid)
    end

    socket = if watch, do: refresh_thing_stats(socket, watch.room), else: socket

    socket
    |> assign(:observations, observations)
    |> update(:canvas_readings, fn readings ->
      if Map.has_key?(readings, key), do: put_in(readings, [key, :state], state), else: readings
    end)
  end

  defp stop_observations(socket) do
    Enum.reduce(Map.keys(socket.assigns.observations), socket, &finish_observation(&2, &1, :paused))
  end

  defp refresh_thing_stats(%{assigns: %{scope: %{room: room}}} = socket, room) when is_pid(room) do
    if Process.alive?(room),
      do: assign(socket, :things, safe(fn -> Room.things(room) end, socket.assigns.things)),
      else: socket
  end

  defp refresh_thing_stats(socket, _), do: socket

  defp apply_effect(socket, nil), do: socket
  defp apply_effect(socket, :room_started), do: room_notice(socket, "started")
  defp apply_effect(socket, {:assign, key, value}), do: assign(socket, key, value)

  defp apply_effect(socket, {:session_metrics, metrics, query}) do
    count = length(metrics.samples)
    message = if count == 1, do: "1 retained sample.", else: "#{count} retained samples."

    socket
    |> assign(metrics: metrics, session_metric_query: query)
    |> measurement_notice("metric-query", message)
  end

  defp apply_effect(socket, {:dataset, dataset}) do
    rows = if dataset.rows == 1, do: "1 row", else: "#{dataset.rows} rows"
    message = "Frozen #{dataset.id} · #{rows}"

    socket
    |> put_flash(:dataset, message)
    |> measurement_notice("freeze-dataset", message)
  end

  defp apply_effect(socket, {:navigate, path}), do: push_patch(socket, to: path)

  defp apply_effect(socket, {:history, history}) do
    count = length(history.panels)
    measured = Enum.count(history.panels, &Board.measured?/1)
    panels = if count == 1, do: "panel", else: "panels"

    summary = "#{measured} of #{count} #{panels} with samples."

    issues =
      history.panels
      |> Enum.filter(&(&1.status in [:refused, :not_queried]))
      |> Enum.map(&metric_absence/1)
      |> Enum.uniq()

    message = Enum.join(["History for #{range_label(history.range)}.", summary | issues], " ")

    socket
    |> assign(history: history, history_range: history.range)
    |> measurement_notice("history-query", message)
  end

  defp apply_effect(socket, {:metric_result, result, draft, room}) do
    [panel] = result.panels
    samples = if Board.measured?(panel), do: "Samples available.", else: metric_absence(panel)

    socket
    |> assign(metric_result: result, metric_draft: draft, metric_room: room)
    |> measurement_notice(
      "metric-compose-query",
      "Metric for #{range_label(result.range)}. #{samples}"
    )
  end

  defp apply_effect(socket, {:analysis_applied, insights}) do
    socket
    |> apply_effect({:insights, insights})
    |> push_event("wotex:analysis:#{insights.run_id}", %{message: Insights.counts(insights)})
  end

  defp apply_effect(socket, {:insights, insights}),
    do: assign(socket, insights: insights, charts: insights.charts)

  defp range_label("5m"), do: "5 minutes"
  defp range_label("15m"), do: "15 minutes"
  defp range_label("1h"), do: "1 hour"

  defp measurement_notice(socket, form_id, message),
    do: push_event(socket, "wotex:measurement:#{form_id}", %{message: message})

  defp resync_island(socket, instance_id) do
    with {:ok, scope} <- Scope.verify(socket),
         {:ok, descriptor} <- island_descriptor(socket, scope.session_id, instance_id),
         {:ok, snapshot} <-
           Islands.snapshot(
             descriptor,
             socket.assigns.island_revision,
             socket.assigns.island_generation
           ) do
      {:noreply,
       socket
       |> assign(:scope, scope)
       |> push_event("wotex:island:#{instance_id}:snapshot", snapshot)}
    else
      {:error, %Error{} = error} -> {:reply, %{"status" => "rejected"}, deny(socket, error)}
      _ -> {:reply, %{"status" => "rejected"}, socket}
    end
  end

  defp admit_island_event(socket, instance_id, payload) do
    with {:ok, scope} <- Scope.verify(socket),
         {:ok, descriptor} <- island_descriptor(socket, scope.session_id, instance_id),
         true <- payload["client_revision"] == to_string(socket.assigns.island_revision),
         {:ok, event} <- Islands.validate_event(descriptor.component, instance_id, payload) do
      acknowledge_island_event(assign(socket, :scope, scope), descriptor.component, event)
    else
      {:error, %Error{} = error} -> {:reply, %{"status" => "rejected"}, deny(socket, error)}
      _ -> {:reply, %{"status" => "rejected"}, socket}
    end
  end

  defp acknowledge_island_event(socket, "canvas", %{
         "event" => "inspect_connection",
         "payload" => %{"id" => id}
       }) do
    case edit_connection(socket, id, :retain) do
      {:ok, socket} -> {:reply, %{"status" => "accepted"}, socket}
      _ -> {:reply, %{"status" => "rejected"}, socket}
    end
  end

  defp acknowledge_island_event(socket, "canvas", %{
         "event" => "propose_connection",
         "payload" => %{"connection" => raw}
       }) do
    with {:ok, scope} <- Scope.verify(socket),
         true <- is_pid(scope.room) and Process.alive?(scope.room) do
      socket =
        socket
        |> assign(:scope, scope)
        |> refresh()

      ids = canvas_ids(socket)

      with true <- is_map(raw) and raw["source"] in ids and raw["target"] in ids,
           {:ok, draft} <-
             Connections.gesture(socket.assigns.connection_state, socket.assigns.things, raw) do
        {:reply, %{"status" => "accepted"},
         socket
         |> assign(
           connection_draft: draft,
           connection_room: scope.room,
           connection_editing: true,
           connection_error: nil,
           connections_open: true,
           sidebar_open: false
         )
         |> push_patch(to: "/things?panel=connections")}
      else
        _ -> {:reply, %{"status" => "rejected"}, socket}
      end
    else
      _ -> {:reply, %{"status" => "rejected"}, socket}
    end
  end

  defp acknowledge_island_event(socket, "canvas", %{
         "event" => "inspect",
         "payload" => %{"id" => id}
       }) do
    case select_canvas_node(socket, id) do
      {:ok, socket} -> {:reply, %{"status" => "accepted"}, socket}
      {:error, error} -> {:reply, %{"status" => "rejected"}, deny(socket, error)}
      :error -> {:reply, %{"status" => "rejected"}, socket}
    end
  end

  defp acknowledge_island_event(socket, "canvas", %{"event" => "open", "payload" => %{"id" => id}}) do
    case open_canvas_tool(socket, id) do
      {:ok, socket} -> {:reply, %{"status" => "accepted"}, socket}
      {:error, error} -> {:reply, %{"status" => "rejected"}, deny(socket, error)}
      :error -> {:reply, %{"status" => "rejected"}, socket}
    end
  end

  defp acknowledge_island_event(socket, "canvas", %{"event" => event, "payload" => %{"id" => id}})
       when event in ~w(read observe pause statistics sources) do
    case Enum.find(socket.assigns.things, &(Canvas.id(&1) == id)) do
      nil ->
        {:reply, %{"status" => "rejected"}, socket}

      thing ->
        result =
          if event in ~w(statistics sources) do
            case select_canvas_node(socket, id) do
              {:ok, socket} ->
                {:ok,
                 assign(
                   socket,
                   :thing_panel,
                   if(event == "statistics", do: :statistics, else: :sources)
                 )}

              error ->
                error
            end
          else
            thing_operation(socket, event, thing.key, ThingProperties.primary(thing))
          end

        case result do
          {:ok, socket} ->
            socket = assign(socket, :canvas_selection, id)
            {:reply, %{"status" => "accepted"}, revise_islands(socket)}

          {:error, error} ->
            {:reply, %{"status" => "rejected", "feedback" => "host"},
             property_failure(socket, event, thing.key, ThingProperties.primary(thing), error)}

          _ ->
            {:reply, %{"status" => "rejected"}, socket}
        end
    end
  end

  defp acknowledge_island_event(socket, "canvas", %{
         "event" => "open_documentation",
         "payload" => %{"view" => %{"layout" => layout, "selection" => selected} = view}
       })
       when map_size(view) == 2 do
    ids = canvas_ids(socket)

    with true <- selected == "" or selected in ids,
         {:ok, _} <- Board.change(socket.assigns.board, {:layout, layout, ids}),
         {:ok, socket} <-
           retain_presentation(socket, layout, if(selected == "", do: nil, else: selected)) do
      {:reply, %{"status" => "accepted"}, socket}
    else
      {:error, error} -> rejected_island(socket, error)
      _ -> {:reply, %{"status" => "rejected"}, socket}
    end
  end

  defp acknowledge_island_event(socket, "canvas", %{"event" => "open_documentation"}),
    do: {:reply, %{"status" => "rejected"}, socket}

  defp acknowledge_island_event(socket, "canvas", %{
         "event" => "save_layout",
         "payload" => %{"layout" => layout}
       }) do
    ids =
      Enum.map(
        Canvas.props(
          socket.assigns.things,
          socket.assigns.runs,
          socket.assigns.canvas_readings,
          nil,
          socket.assigns.connection_state
        )[
          "nodes"
        ],
        & &1["id"]
      )

    case change_board(socket, {:layout, layout, ids}) do
      {:ok, socket} -> {:reply, %{"status" => "accepted"}, socket}
      {:error, error} -> rejected_island(socket, error)
    end
  end

  defp acknowledge_island_event(socket, "canvas", %{"event" => event, "payload" => %{"id" => id}})
       when event in ~w(pin_refresh pin_pause pin_resume pin_remove pin_open_run) do
    case pin_action(socket, event, id) do
      {:ok, socket} -> {:reply, %{"status" => "accepted"}, socket}
      {:error, error} -> rejected_island(socket, error)
    end
  end

  defp acknowledge_island_event(socket, _, %{"command_id" => nil}) do
    {:reply, %{"status" => "accepted"}, socket}
  end

  defp acknowledge_island_event(socket, _, %{"command_id" => command_id}) do
    if command_id in socket.assigns.island_commands do
      {:reply, %{"status" => "duplicate"}, socket}
    else
      commands = Enum.take([command_id | socket.assigns.island_commands], 64)
      {:reply, %{"status" => "accepted"}, assign(socket, :island_commands, commands)}
    end
  end

  defp rejected_island(socket, error) do
    {:noreply, socket} = reject_event(socket, error)
    {:reply, %{"status" => "rejected"}, socket}
  end

  defp island_descriptor(socket, session_id, instance_id) do
    contextual =
      case socket.assigns.live_action do
        :run ->
          chart_descriptors(socket.assigns.charts, session_id)

        :metrics ->
          [metric_grid_descriptor(socket.assigns.metrics, session_id)]

        _ ->
          []
      end

    canvas = %{
      component: "canvas",
      id: Islands.id(session_id, "connected-things"),
      props:
        Canvas.props(
          socket.assigns.things,
          socket.assigns.runs,
          socket.assigns.canvas_readings,
          socket.assigns.canvas_selection,
          socket.assigns.connection_state
        )
        |> Board.decorate(socket.assigns.board, socket.assigns.active_pins)
    }

    descriptors = [canvas | contextual]

    case Enum.find(descriptors, &(&1 && &1.id == instance_id)) do
      nil -> {:error, :unknown_island}
      descriptor -> {:ok, descriptor}
    end
  end

  defp select_canvas_node(socket, "pin-" <> _ = id) do
    with {:ok, scope} <- Scope.verify(socket),
         {:ok, board} <- Sessions.board(scope.token),
         {:ok, _} <- Board.fetch(board, id) do
      {:ok,
       socket
       |> assign(scope: scope, board: board, selected_pin: id, board_search_result: nil)
       |> push_patch(to: "/metrics?" <> Query.encode(%{"pin" => id}))}
    else
      {:error, %Error{code: :unknown_pin}} -> :error
      {:error, error} -> {:error, error}
    end
  end

  defp select_canvas_node(socket, id) when is_binary(id) do
    case Scope.verify(socket) do
      {:ok, scope} ->
        socket =
          socket
          |> assign(:scope, scope)
          |> assign(:board_search_result, nil)
          |> refresh()

        props =
          Canvas.props(
            socket.assigns.things,
            socket.assigns.runs,
            socket.assigns.canvas_readings,
            nil,
            socket.assigns.connection_state
          )

        if Enum.any?(props["nodes"], &(&1["id"] == id)) do
          socket =
            socket
            |> assign(:canvas_selection, id)
            |> revise_islands()

          socket =
            cond do
              id == "process-smart-room" ->
                push_patch(socket, to: "/experiments?experiment=smart_room")

              socket.assigns.live_action == :things and not socket.assigns.connections_open and
                  not socket.assigns.board_search_open ->
                socket

              true ->
                push_patch(socket, to: "/things")
            end

          {:ok, socket}
        else
          :error
        end

      {:error, error} ->
        {:error, error}
    end
  end

  defp select_canvas_node(_, _), do: :error

  defp open_canvas_tool(socket, tool) when tool in ~w(add connections experiments metrics) do
    case Scope.verify(socket) do
      {:ok, scope} ->
        path =
          case tool do
            "add" ->
              "/things?panel=import"

            "connections" ->
              "/things?panel=connections"

            "experiments" ->
              "/experiments?" <> Query.encode(%{"experiment" => socket.assigns.selected_experiment})

            "metrics" ->
              "/metrics"
          end

        {:ok,
         socket
         |> assign(
           scope: scope,
           sidebar_open: false,
           connection_editing: false,
           connections_open: tool == "connections",
           board_search_result: nil
         )
         |> push_patch(to: path)}

      {:error, error} ->
        {:error, error}
    end
  end

  defp open_canvas_tool(_, _), do: :error

  defp chart_descriptors(charts, session_id) do
    charts
    |> Enum.with_index()
    |> Enum.map(fn {chart, index} ->
      %{
        component: "chart",
        id: Islands.id(session_id, "run-chart-#{index}"),
        props: Islands.chart_props(chart)
      }
    end)
  end

  defp metric_grid_descriptor(nil, _), do: nil

  defp metric_grid_descriptor(metrics, session_id) do
    {columns, rows} = metric_grid(metrics)

    %{
      component: "data-grid",
      id: Islands.id(session_id, "metric-samples"),
      props: Islands.data_grid_props("Bounded session metric samples", columns, rows)
    }
  end

  defp revise_islands(socket), do: update(socket, :island_revision, &(&1 + 1))

  defp selected_pin(board, id) do
    case Board.fetch(board, id) do
      {:ok, pin} -> pin
      _ -> nil
    end
  end

  defp run_pin?(board, id), do: match?(%{kind: :run}, selected_pin(board, id))

  defp metric_draft(params) when is_map(params) do
    keys = Map.keys(params) -- ~w(_target _unused_metric _unused_range)
    target? = not Map.has_key?(params, "_target") or params["_target"] in [["metric"], ["range"]]

    unused? =
      Enum.all?(
        ~w(_unused_metric _unused_range),
        &(not Map.has_key?(params, &1) or params[&1] == "")
      )

    with true <- Enum.sort(keys) == ~w(metric range) and target? and unused?,
         true <- params["range"] in HistoryPanels.ranges(),
         {:ok, [_]} <- Panels.select([params["metric"]]) do
      {:ok, %{metric: params["metric"], range: params["range"]}}
    else
      _ ->
        {:error,
         Error.new(:invalid_metric_query, :metrics, "Choose a catalogue metric and supported range")}
    end
  end

  defp metric_draft(_),
    do: {:error, Error.new(:invalid_metric_query, :metrics, "Query is malformed")}

  defp load_board(%{assigns: %{scope: %{token: token, room: room}}} = socket) do
    case Sessions.board(token) do
      {:ok, board} ->
        board =
          if socket.assigns.presentation_layout != nil and
               socket.assigns.presentation_revision == board.revision do
            %{board | layout: socket.assigns.presentation_layout}
          else
            board
          end

        active =
          if socket.assigns.board_room == room, do: socket.assigns.active_pins, else: MapSet.new()

        eligible = MapSet.new(for pin <- board.pins, not pin.paused, do: pin.id)

        socket =
          assign(socket,
            board: board,
            board_room: room,
            property_errors:
              if(socket.assigns.board_room == room, do: socket.assigns.property_errors, else: %{}),
            active_pins: MapSet.intersection(active, eligible)
          )

        if socket.assigns.metric_room in [nil, room],
          do: socket,
          else: assign(socket, metric_result: nil, metric_room: nil)

      _ ->
        assign(socket, board: Board.empty(), active_pins: MapSet.new())
    end
  end

  defp load_board(socket), do: socket

  defp change_board(socket, operation) do
    with {:ok, scope} <- Scope.verify(socket),
         {:ok, board} <- Sessions.change_board(scope.token, scope.room, operation) do
      {:ok,
       socket
       |> assign(scope: scope, board: board)
       |> revise_islands()}
    end
  end

  defp pin_action(socket, event, id) do
    with {:ok, scope} <- Scope.verify(socket),
         {:ok, board} <- Sessions.board(scope.token),
         {:ok, pin} <- Board.fetch(board, id) do
      socket
      |> assign(scope: scope, board: board)
      |> apply_pin_action(pin, event)
    end
  end

  defp apply_pin_action(socket, %{kind: :run, error: nil} = pin, "pin_open_run"),
    do: {:ok, push_patch(socket, to: pin.path)}

  defp apply_pin_action(_, %{kind: :run}, event) when event != "pin_remove",
    do:
      {:error,
       Error.new(:invalid_board_operation, :workbench, "Captured Run pins cannot refresh or resume")}

  defp apply_pin_action(_, _, "pin_open_run"),
    do: {:error, Error.new(:invalid_board_operation, :workbench, "Choose a captured Run pin")}

  defp apply_pin_action(socket, pin, event) do
    id = pin.id

    case event do
      "pin_remove" ->
        with {:ok, socket} <- change_board(socket, {:remove, id}) do
          message =
            if Map.get(pin, :kind) == :run,
              do: "Run result removed from the board.",
              else: "Metric removed from the board."

          socket =
            socket
            |> update(:active_pins, &MapSet.delete(&1, id))
            |> pin_notice(message)

          {:ok,
           if(socket.assigns.selected_pin == id, do: push_patch(socket, to: "/"), else: socket)}
        end

      "pin_pause" ->
        with {:ok, socket} <- change_board(socket, {:pause, id, true}) do
          {:ok,
           socket
           |> update(:active_pins, &MapSet.delete(&1, id))
           |> pin_notice("Automatic refresh paused.")}
        end

      "pin_resume" ->
        with {:ok, scope} <- Scope.admit(socket, :query),
             {:ok, socket} <- change_board(assign(socket, :scope, scope), {:pause, id, false}) do
          socket = update(socket, :active_pins, &MapSet.put(&1, id))

          {:ok,
           socket
           |> start_pin_refresh([pin])
           |> pin_notice("Automatic refresh resumed.")}
        end

      "pin_refresh" ->
        with {:ok, scope} <- Scope.admit(socket, :query),
             do: {:ok, start_pin_refresh(assign(socket, :scope, scope), [pin], id)}
    end
  end

  # Only an explicit refresh needs an announcement. A subsequent change of state
  # supersedes its notice, even though the in-flight read may still complete.
  defp pin_notice(socket, message) do
    socket
    |> update(:pin_refresh, fn
      nil -> nil
      pending -> %{pending | requested: nil}
    end)
    |> push_event("wotex:pin-updated", %{message: message})
  end

  defp report_pin_refresh(socket, nil), do: socket

  defp report_pin_refresh(socket, id) do
    case Board.fetch(socket.assigns.board, id) do
      {:ok, %{error: nil}} -> pin_notice(socket, "Metric refreshed.")
      {:ok, _} -> pin_notice(socket, "Refresh unavailable. Previous data retained.")
      {:error, _} -> socket
    end
  end

  defp start_pin_refresh(socket, pins, requested \\ nil)
  defp start_pin_refresh(socket, [], _), do: socket

  defp start_pin_refresh(%{assigns: %{pin_refresh: %{}}} = socket, _, requested) do
    if requested,
      do: push_event(socket, "wotex:pin-updated", %{message: "Another refresh is in progress."}),
      else: socket
  end

  defp start_pin_refresh(socket, pins, requested) do
    case room_history(socket.assigns.scope.room) do
      {:ok, binding} ->
        rotation = socket.assigns.pin_refresh_rotation

        socket
        |> assign(
          pin_refresh: %{room: socket.assigns.scope.room, requested: requested},
          pin_refresh_rotation: rotation + 1
        )
        |> start_async(:pin_refresh, fn -> BoardHistory.load(binding, pins, rotation) end)

      {:error, _} ->
        if requested,
          do: pin_notice(socket, "Refresh unavailable. Previous data retained."),
          else: socket
    end
  end

  defp refresh(%{assigns: %{scope: %{room: room, session_id: session_id}}} = socket)
       when is_pid(room) do
    socket =
      socket
      |> load_board()
      |> load_room_profiles()

    if Process.alive?(room) do
      runs = safe(fn -> Room.runs(room) end, [])
      things = safe(fn -> Room.things(room) end, [])
      snapshot = safe(fn -> Room.snapshot(room) end, nil)

      metrics =
        case Metrics.query(Keyword.put(socket.assigns.session_metric_query, :scope, session_id)) do
          {:ok, result} -> result
          {:error, :unavailable} -> nil
        end

      socket
      |> assign(:runs, runs)
      |> assign(:things, things)
      |> load_connections()
      |> assign(:snapshot, snapshot)
      |> assign(:metrics, metrics)
      |> reload_run()
    else
      empty_room(socket)
    end
  end

  defp refresh(socket) do
    socket
    |> load_board()
    |> load_room_profiles()
    |> empty_room()
  end

  defp load_room_profiles(%{assigns: %{scope: %{token: token}}} = socket) do
    profiles = safe(fn -> Sessions.room_profiles(token) end, {:ok, []})

    assign(
      socket,
      :room_profiles,
      case profiles do
        {:ok, choices} -> choices
        _ -> []
      end
    )
  end

  defp load_room_profiles(socket), do: assign(socket, :room_profiles, [])

  defp empty_room(socket) do
    socket
    |> stop_observations()
    |> assign(:runs, [])
    |> assign(:things, [])
    |> assign(:connection_state, Connections.new([]))
    |> assign(:snapshot, nil)
    |> assign(:metrics, nil)
    |> assign(:history, nil)
    |> assign(:run, nil)
    |> assign(:charts, [])
    |> assign(:insights, nil)
    |> assign(:canvas_readings, %{})
    |> assign(:property_errors, %{})
    |> assign(:metric_result, nil)
    |> assign(:metric_room, nil)
    |> assign(:investigation_results, [])
    |> assign(:investigation_room, nil)
    |> assign(:answer, nil)
    |> assign(:active_pins, MapSet.new())
    |> update(:board, &Board.clear_results/1)
  end

  defp load_action(socket, :run, %{"id" => id} = params) do
    socket =
      if socket.assigns[:run_id] != id,
        do: assign(socket, answer: nil, investigation_results: []),
        else: socket

    socket =
      socket
      |> assign(:run_id, id)
      |> refresh()
      |> reload_run()

    case RunPresentation.view(params) do
      {:ok, view} ->
        socket = assign(socket, run_view: view, run_clock: System.monotonic_time(:millisecond))

        if Map.has_key?(params, "analysis"),
          do: load_analysis(socket, params["analysis"]),
          else: socket

      {:error, error} ->
        error_flash(assign(socket, :run_view, :result), error)
    end
  end

  defp load_action(socket, :experiments, params) do
    selected =
      case params do
        %{} when map_size(params) == 0 ->
          {:ok, socket.assigns.selected_experiment}

        %{"experiment" => id} when map_size(params) == 1 ->
          with {:ok, experiment} <- Experiments.fetch(id), do: {:ok, experiment.id}

        _ ->
          {:error, Error.new(:invalid_parameters, :admission, "experiment link is malformed")}
      end

    socket =
      socket
      |> assign(:run_id, nil)
      |> refresh()

    case selected do
      {:ok, id} -> assign(socket, :selected_experiment, id)
      {:error, error} -> assign(socket, :experiment_link_error, error)
    end
  end

  defp load_action(socket, :things, %{"panel" => "connections"} = params)
       when map_size(params) == 1 do
    socket
    |> assign(run_id: nil, connections_open: true)
    |> refresh()
  end

  defp load_action(socket, :things, %{"panel" => "search"} = params)
       when map_size(params) == 1 do
    socket
    |> assign(run_id: nil, board_search_open: true)
    |> refresh()
  end

  defp load_action(socket, :things, %{"panel" => "import"} = params) when map_size(params) == 1 do
    socket
    |> assign(run_id: nil, canvas_selection: "import")
    |> refresh()
  end

  defp load_action(socket, :things, params) when map_size(params) == 0,
    do:
      socket
      |> assign(:run_id, nil)
      |> refresh()

  defp load_action(socket, :things, _) do
    socket
    |> assign(run_id: nil, canvas_selection: nil)
    |> refresh()
    |> error_flash(Error.new(:invalid_parameters, :admission, "Thing link is malformed"))
  end

  defp load_action(socket, :metrics, params) do
    selected =
      case params do
        %{} when map_size(params) == 0 ->
          {:ok, socket.assigns.scope.dashboard_panels}

        %{"panels" => panel_ids, "selection" => "custom"} when map_size(params) == 2 ->
          with {:ok, panels} <- Panels.select(panel_ids), do: {:ok, Enum.map(panels, & &1.id)}

        %{"pin" => id} when map_size(params) == 1 ->
          with {:ok, board} <- Sessions.board(socket.assigns.scope.token),
               {:ok, _} <- Board.fetch(board, id),
               do: {:ok, socket.assigns.scope.dashboard_panels}

        _ ->
          {:error, Error.new(:invalid_panels, :metrics, "metric deep link is not admitted")}
      end

    case selected do
      {:ok, panel_ids} ->
        socket
        |> assign(:run_id, nil)
        |> assign(:selected_pin, params["pin"])
        |> assign(:dashboard_panels, panel_ids)
        |> assign(:history, nil)
        |> refresh()

      {:error, error} ->
        socket
        |> assign(:run_id, nil)
        |> assign(:selected_pin, params["pin"])
        |> assign(:dashboard_panels, socket.assigns.scope.dashboard_panels)
        |> refresh()
        |> error_flash(error)
    end
  end

  defp load_action(socket, :evidence, params) do
    case params do
      %{} when map_size(params) == 0 ->
        socket
        |> assign(run_id: nil, evidence_selected: false)
        |> refresh()

      %{"run" => id} when map_size(params) == 1 and is_binary(id) and byte_size(id) <= 128 ->
        socket
        |> assign(run_id: id, evidence_selected: true)
        |> refresh()

      _ ->
        socket
        |> assign(run_id: nil, evidence_selected: true)
        |> refresh()
        |> error_flash(Error.new(:invalid_parameters, :admission, "evidence link is malformed"))
    end
  end

  defp load_action(socket, :workbench, _),
    do: refresh(assign(socket, run_id: nil, board_search_result: nil))

  defp load_action(socket, _, _), do: refresh(assign(socket, :run_id, nil))

  defp dashboard_path(panel_ids) do
    "/metrics?" <> Query.encode(%{"panels" => panel_ids, "selection" => "custom"})
  end

  defp load_analysis(%{assigns: %{run: %Run{} = run}} = socket, params) do
    case Insights.analyze(run, params) do
      {:ok, insights} -> apply_effect(socket, {:insights, insights})
      {:error, error} -> error_flash(socket, error)
    end
  end

  defp load_analysis(socket, _), do: socket

  defp refresh_run_state(%{assigns: %{live_action: action, scope: %{room: room}}} = socket)
       when action in [:run, :evidence] and is_pid(room) do
    socket
    |> assign(:runs, safe(fn -> Room.runs(room) end, []))
    |> reload_run()
  end

  defp refresh_run_state(%{assigns: %{live_action: action, scope: %{room: nil}}} = socket)
       when action in [:run, :evidence],
       do: empty_room(socket)

  defp refresh_run_state(socket), do: socket

  defp reload_run(%{assigns: %{run_id: id, scope: %{room: room}}} = socket)
       when is_binary(id) and is_pid(room) do
    case safe(fn -> Room.fetch_run(room, id) end, {:error, :unavailable}) do
      {:ok, run} ->
        case socket.assigns.insights do
          %{run_id: run_id} = insights when run_id == run.id ->
            assign(socket, run: run, charts: insights.charts)

          _ ->
            assign(socket, run: run, charts: RunPresentation.charts(run), insights: nil)
        end

      {:error, _} ->
        assign(socket, run: nil, charts: [], insights: nil)
    end
  end

  defp reload_run(socket), do: assign(socket, run: nil, charts: [])

  defp canvas_ids(socket) do
    props =
      Canvas.props(
        socket.assigns.things,
        socket.assigns.runs,
        socket.assigns.canvas_readings,
        nil,
        socket.assigns.connection_state
      )

    Enum.map(props["nodes"], & &1["id"]) ++ Enum.map(socket.assigns.board.pins, & &1.id)
  end

  defp retain_presentation(socket, layout, selection) do
    with {:ok, scope} <- Scope.verify(socket),
         true <- scope.room == socket.assigns.board_room do
      assigns = socket.assigns

      value = %{
        path: assigns.presentation_path,
        layout: layout,
        experiment_forms: assigns.experiment_forms,
        selected_experiment: assigns.selected_experiment,
        canvas_readings: ThingReadings.pause(assigns.canvas_readings),
        canvas_selection: selection,
        metric_draft: assigns.metric_draft,
        prompt: assigns.investigation.prompt,
        metric_result: assigns.metric_result,
        answer: assigns.answer,
        investigation_results: assigns.investigation_results,
        connection_draft: assigns.connection_draft,
        connection_editing: assigns.connection_editing
      }

      with :ok <- Sessions.put_presentation(scope.token, scope.room, value),
           do: {:ok, finish_presentation(socket, scope)}
    else
      false -> {:error, Error.new(:room_changed, :session, "Room changed; reopen documentation")}
      error -> error
    end
  end

  defp finish_presentation(socket, scope) do
    socket
    |> stop_observations()
    |> assign(:scope, scope)
    |> cancel_investigation_on_navigation()
  end

  defp restore_presentation(%{assigns: %{scope: %{token: token, room: room}}} = socket) do
    mode = if connected?(socket), do: :take, else: :read

    case Sessions.presentation(token, mode) do
      {:ok, value} when is_map(value) ->
        socket
        |> assign(
          Map.take(
            value,
            ~w(experiment_forms selected_experiment canvas_readings canvas_selection metric_draft metric_result answer investigation_results connection_draft connection_editing)a
          )
        )
        |> assign(
          presentation_layout: value.layout,
          presentation_revision: socket.assigns.board.revision,
          board: %{socket.assigns.board | layout: value.layout || socket.assigns.board.layout},
          investigation: %{investigation_state() | prompt: value.prompt},
          investigation_room: room,
          metric_room: room,
          connection_room: room
        )

      _ ->
        socket
    end
  end

  defp restore_presentation(socket), do: socket

  defp workbench_path(url) do
    uri = URI.parse(url)
    path = uri.path <> if(uri.query, do: "?" <> uri.query, else: "")
    if WotexLabWorkbench.Presentation.path?(path), do: path, else: "/"
  end

  defp investigation_context(socket, scope) do
    runs = safe(fn -> Room.runs(scope.room) end, [])
    selected_id = if(socket.assigns.live_action in [:run, :evidence], do: socket.assigns[:run_id])

    case RunContext.select(runs, selected_id) do
      {:error, :no_run} when socket.assigns.live_action == :metrics -> {:ok, nil, nil}
      other -> other
    end
  end

  defp cancel_investigation_on_navigation(
         %{assigns: %{investigation: %{state: :running, request: request}}} = socket
       ) do
    _ = Broker.cancel(request)

    socket
    |> assign(:investigation, %{investigation_state() | prompt: socket.assigns.investigation.prompt})
    |> assign(answer: nil, investigation_results: [], investigation_room: nil)
  end

  defp cancel_investigation_on_navigation(socket), do: socket

  defp investigation_state do
    case Broker.status() do
      %{running: true} -> %{state: :busy, request: nil, prompt: ""}
      %{running: false} -> %{state: :idle, request: nil, prompt: ""}
      _ -> %{state: :disabled, request: nil, prompt: ""}
    end
  end

  defp investigation_failure(socket, reason) do
    answer = Answer.from_result({:error, reason}, provider_status())
    investigation = %{investigation_state() | prompt: socket.assigns.investigation.prompt}
    assign(socket, answer: answer, investigation: investigation, investigation_results: [])
  end

  defp valid_prompt?(prompt),
    do:
      is_binary(prompt) and String.valid?(prompt) and byte_size(prompt) <= 4_096 and
        String.length(prompt) <= 512

  defp put_prompt(socket, prompt),
    do: assign(socket, :investigation, %{socket.assigns.investigation | prompt: prompt})

  defp admit_prompt(prompt),
    do:
      if(valid_prompt?(prompt) and String.trim(prompt) != "",
        do: :ok,
        else: {:error, :invalid_prompt}
      )

  defp investigation_available do
    case Broker.status() do
      %{running: false} -> :ok
      %{running: true} -> {:error, :investigation_busy}
      _ -> {:error, :investigation_disabled}
    end
  end

  defp metrics_prompt_reason(%{state: :idle}, nil), do: "Start a room to ask about its metrics."
  defp metrics_prompt_reason(%{state: :idle}, _), do: "Room history · last 5 min"
  defp metrics_prompt_reason(%{state: :running}, _), do: "Investigating…"

  defp metrics_prompt_reason(%{state: :busy}, _),
    do: "Investigation busy. Edit the question to retry."

  defp metrics_prompt_reason(_, _), do: "Provider unavailable. Use Build query."

  defp investigation_results({:ok, %{metric_results: results}}) when is_list(results),
    do: Enum.take(results, 8)

  defp investigation_results(_), do: []

  defp link_metric_sources(answer, results) do
    destinations =
      for {history, index} <- Enum.with_index(results),
          panel <- history.panels,
          digest <- panel.digests,
          into: %{},
          do: {"Recorded evidence " <> digest, "#investigation-metric-#{index}"}

    %{
      answer
      | sources:
          Enum.map(answer.sources, fn source ->
            case Map.fetch(destinations, source.label) do
              {:ok, href} -> %{source | href: href}
              :error -> source
            end
          end)
    }
  end

  defp provider_status do
    Provider.status()
  catch
    :exit, _ -> %{}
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

  defp room_history(room) do
    Room.history(room)
  catch
    :exit, _ -> {:error, Error.new(:history_unavailable, :metrics, "room history is unavailable")}
  end

  defp safe(fun, fallback) do
    fun.()
  catch
    :exit, _ -> fallback
  end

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

  defp deny(socket, %Error{code: code}) do
    socket
    |> stop_observations()
    |> assign(scope: nil, denied: Atom.to_string(code))
  end

  defp error_flash(%{assigns: %{canvas_selection: "import"}} = socket, %Error{code: code})
       when code in [:td_rejected, :td_too_large],
       do: assign(socket, :registration, code)

  defp error_flash(socket, %Error{} = error),
    do: put_flash(socket, :error, "#{error.code}: #{error.message}")

  defp error_flash(socket, other),
    do: put_flash(socket, :error, "operation failed: #{inspect(other, limit: 4)}")

  defp reject_event(socket, %Error{code: :session_unavailable} = error),
    do: {:noreply, deny(socket, error)}

  defp reject_event(socket, error) do
    case Scope.verify(socket) do
      {:ok, scope} -> {:noreply, error_flash(assign(socket, :scope, scope), error)}
      {:error, denied} -> {:noreply, deny(socket, denied)}
    end
  end
end
