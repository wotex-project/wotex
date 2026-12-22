defmodule WotexLabWorkbenchWeb.WorkbenchLive.RoomState do
  @moduledoc """
  Loads what the page shows from the room and the session.

  Part of `WotexLabWorkbenchWeb.WorkbenchLive`, which receives the events.
  """

  import Phoenix.Component, only: [assign: 2, assign: 3, update: 3]
  import WotexLabWorkbenchWeb.WorkbenchLive.Observations, only: [stop_observations: 1]
  import WotexLabWorkbenchWeb.WorkbenchLive.RoomCalls, only: [safe: 2]

  alias Phoenix.LiveView.Socket
  alias WotexLabWorkbench.{Board, Connections, Metrics, Room, RunPresentation, Sessions}

  @doc "Loads the connections between Things and scenarios."
  @spec load_connections(Socket.t()) :: Socket.t()
  def load_connections(%{assigns: %{scope: %{room: room}}} = socket) when is_pid(room) do
    if Process.alive?(room) do
      model = safe(fn -> Room.connections(room) end, socket.assigns.connection_state)
      assign(socket, :connection_state, model)
    else
      assign(socket, :connection_state, Connections.new([]))
    end
  end

  def load_connections(socket), do: assign(socket, :connection_state, Connections.new([]))

  @doc "Marks the Svelte parts as changed, so that they are sent again."
  @spec revise_islands(Socket.t()) :: Socket.t()
  def revise_islands(socket), do: update(socket, :island_revision, &(&1 + 1))

  @doc "Loads the board. Results of another room are removed."
  @spec load_board(Socket.t()) :: Socket.t()
  def load_board(%{assigns: %{scope: %{token: token, room: room}}} = socket) do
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

  def load_board(socket), do: socket

  @doc "Loads everything that the page shows."
  @spec refresh(Socket.t()) :: Socket.t()
  def refresh(%{assigns: %{scope: %{room: room, session_id: session_id}}} = socket)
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

  def refresh(socket) do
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

  @doc "Loads the runs again, on a page that shows one."
  @spec refresh_run_state(Socket.t()) :: Socket.t()
  def refresh_run_state(%{assigns: %{live_action: action, scope: %{room: room}}} = socket)
      when action in [:run, :evidence] and is_pid(room) do
    socket
    |> assign(:runs, safe(fn -> Room.runs(room) end, []))
    |> reload_run()
  end

  def refresh_run_state(%{assigns: %{live_action: action, scope: %{room: nil}}} = socket)
      when action in [:run, :evidence],
      do: empty_room(socket)

  def refresh_run_state(socket), do: socket

  @doc "Loads the run that the page shows."
  @spec reload_run(Socket.t()) :: Socket.t()
  def reload_run(%{assigns: %{run_id: id, scope: %{room: room}}} = socket)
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

  def reload_run(socket), do: assign(socket, run: nil, charts: [])
end
