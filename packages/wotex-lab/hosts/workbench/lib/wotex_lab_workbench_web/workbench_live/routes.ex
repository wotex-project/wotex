defmodule WotexLabWorkbenchWeb.WorkbenchLive.Routes do
  @moduledoc """
  Loads the page for an address.

  Part of `WotexLabWorkbenchWeb.WorkbenchLive`, which receives the events.
  """

  import Phoenix.Component, only: [assign: 2, assign: 3]
  import WotexLabWorkbenchWeb.WorkbenchLive.Commands, only: [apply_effect: 2]
  import WotexLabWorkbenchWeb.WorkbenchLive.Feedback, only: [error_flash: 2]
  import WotexLabWorkbenchWeb.WorkbenchLive.RoomState, only: [refresh: 1, reload_run: 1]

  alias Phoenix.LiveView.Socket
  alias Wotex.Lab.Error
  alias WotexLabWorkbench.{Board, Experiments, Insights, Run, RunPresentation, Sessions}
  alias WotexLabWorkbench.Observability.Panels

  @doc "Loads the page. A wrong address gives an error, and a page that still works."
  @spec load_action(Socket.t(), atom(), map()) :: Socket.t()
  def load_action(socket, :run, %{"id" => id} = params) do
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

  def load_action(socket, :experiments, params) do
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

  def load_action(socket, :things, %{"panel" => "connections"} = params)
      when map_size(params) == 1 do
    socket
    |> assign(run_id: nil, connections_open: true)
    |> refresh()
  end

  def load_action(socket, :things, %{"panel" => "search"} = params)
      when map_size(params) == 1 do
    socket
    |> assign(run_id: nil, board_search_open: true)
    |> refresh()
  end

  def load_action(socket, :things, %{"panel" => "import"} = params) when map_size(params) == 1 do
    socket
    |> assign(run_id: nil, canvas_selection: "import")
    |> refresh()
  end

  def load_action(socket, :things, params) when map_size(params) == 0,
    do:
      socket
      |> assign(:run_id, nil)
      |> refresh()

  def load_action(socket, :things, _) do
    socket
    |> assign(run_id: nil, canvas_selection: nil)
    |> refresh()
    |> error_flash(Error.new(:invalid_parameters, :admission, "Thing link is malformed"))
  end

  def load_action(socket, :metrics, params) do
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

  def load_action(socket, :evidence, params) do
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

  def load_action(socket, :workbench, _),
    do: refresh(assign(socket, run_id: nil, board_search_result: nil))

  def load_action(socket, _, _), do: refresh(assign(socket, :run_id, nil))

  defp load_analysis(%{assigns: %{run: %Run{} = run}} = socket, params) do
    case Insights.analyze(run, params) do
      {:ok, insights} -> apply_effect(socket, {:insights, insights})
      {:error, error} -> error_flash(socket, error)
    end
  end

  defp load_analysis(socket, _), do: socket
end
