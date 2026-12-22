defmodule WotexLabWorkbenchWeb.WorkbenchLive.Commands do
  @moduledoc """
  Runs a command in the room and shows its result.

  Part of `WotexLabWorkbenchWeb.WorkbenchLive`, which receives the events.
  """

  import Phoenix.Component, only: [assign: 2, assign: 3]
  import Phoenix.LiveView, only: [push_event: 3, push_patch: 2, put_flash: 3]
  import WotexLabWorkbenchWeb.Components.MetricComposer, only: [metric_absence: 1]

  import WotexLabWorkbenchWeb.WorkbenchLive.Feedback,
    only: [error_flash: 2, measurement_notice: 3, reject_event: 2]

  import WotexLabWorkbenchWeb.WorkbenchLive.Observations, only: [stop_observations: 1]
  import WotexLabWorkbenchWeb.WorkbenchLive.RoomState, only: [refresh: 1, revise_islands: 1]

  alias Phoenix.LiveView.Socket
  alias Wotex.Lab.Error
  alias WotexLabWorkbench.{Board, Insights, Room, Run}
  alias WotexLabWorkbenchWeb.Scope

  @doc "Starts an experiment. The page then opens the run."
  @spec start_experiment(map(), String.t(), keyword()) ::
          {:ok, map(), tuple()} | {:error, Error.t()}
  def start_experiment(scope, id, params) do
    with {:ok, run} <- Room.start_run(scope.room, id, params) do
      {:ok, scope, {:navigate, "/runs/#{run.id}"}}
    end
  end

  @doc "Approves or stops the Action that the page shows."
  @spec review(Socket.t(), term(), term(), atom(), atom() | tuple()) :: {:noreply, Socket.t()}
  def review(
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

  def review(socket, _, _, _, _), do: reject_review(socket)

  @doc "Says that the Action on the page is not the current one."
  @spec reject_review(Socket.t()) :: {:noreply, Socket.t()}
  def reject_review(socket),
    do: reject_event(socket, Error.new(:review_mismatch, :room, "Reopen the current Action review"))

  @doc "Starts a room, unless there is one."
  @spec start_room(Socket.t(), atom() | tuple()) :: {:noreply, Socket.t()}
  def start_room(socket, command) do
    effect = if is_nil(socket.assigns.scope.room), do: :room_started
    command(socket, command, fn scope -> {:ok, scope, effect} end)
  end

  @doc "Tells the browser that the room started or ended."
  @spec room_notice(Socket.t(), String.t()) :: Socket.t()
  def room_notice(socket, state) do
    socket
    |> assign(:sidebar_open, false)
    |> push_event("wotex:room-changed", %{state: state})
  end

  @doc "Checks the session, calls `fun` with it and shows the result."
  @spec command(Socket.t(), atom() | tuple(), (map() -> {:ok, map(), term()} | {:error, term()})) ::
          {:noreply, Socket.t()}
  def command(socket, command, fun) do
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

  @doc "Shows the result of a command."
  @spec apply_effect(Socket.t(), term()) :: Socket.t()
  def apply_effect(socket, nil), do: socket

  def apply_effect(socket, :room_started), do: room_notice(socket, "started")

  def apply_effect(socket, {:assign, key, value}), do: assign(socket, key, value)

  def apply_effect(socket, {:session_metrics, metrics, query}) do
    count = length(metrics.samples)
    message = if count == 1, do: "1 retained sample.", else: "#{count} retained samples."

    socket
    |> assign(metrics: metrics, session_metric_query: query)
    |> measurement_notice("metric-query", message)
  end

  def apply_effect(socket, {:dataset, dataset}) do
    rows = if dataset.rows == 1, do: "1 row", else: "#{dataset.rows} rows"
    message = "Frozen #{dataset.id} · #{rows}"

    socket
    |> put_flash(:dataset, message)
    |> measurement_notice("freeze-dataset", message)
  end

  def apply_effect(socket, {:navigate, path}), do: push_patch(socket, to: path)

  def apply_effect(socket, {:history, history}) do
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

  def apply_effect(socket, {:metric_result, result, draft, room}) do
    [panel] = result.panels
    samples = if Board.measured?(panel), do: "Samples available.", else: metric_absence(panel)

    socket
    |> assign(metric_result: result, metric_draft: draft, metric_room: room)
    |> measurement_notice(
      "metric-compose-query",
      "Metric for #{range_label(result.range)}. #{samples}"
    )
  end

  def apply_effect(socket, {:analysis_applied, insights}) do
    socket
    |> apply_effect({:insights, insights})
    |> push_event("wotex:analysis:#{insights.run_id}", %{message: Insights.counts(insights)})
  end

  def apply_effect(socket, {:insights, insights}),
    do: assign(socket, insights: insights, charts: insights.charts)

  defp range_label("5m"), do: "5 minutes"

  defp range_label("15m"), do: "15 minutes"

  defp range_label("1h"), do: "1 hour"
end
