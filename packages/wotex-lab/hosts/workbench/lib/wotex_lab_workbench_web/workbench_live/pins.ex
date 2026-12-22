defmodule WotexLabWorkbenchWeb.WorkbenchLive.Pins do
  @moduledoc """
  The metrics and results that the user keeps on the board.

  Part of `WotexLabWorkbenchWeb.WorkbenchLive`, which receives the events.
  """

  import Phoenix.Component, only: [assign: 2, assign: 3, update: 3]
  import Phoenix.LiveView, only: [push_event: 3, push_patch: 2, start_async: 3]
  import WotexLabWorkbenchWeb.WorkbenchLive.RoomCalls, only: [room_history: 1]
  import WotexLabWorkbenchWeb.WorkbenchLive.RoomState, only: [revise_islands: 1]

  alias Phoenix.LiveView.Socket
  alias Wotex.Lab.Error
  alias WotexLabWorkbench.{Board, BoardHistory, Sessions}
  alias WotexLabWorkbenchWeb.Scope

  @doc "Finds a pin, or returns `nil`."
  @spec selected_pin(map(), term()) :: map() | nil
  def selected_pin(board, id) do
    case Board.fetch(board, id) do
      {:ok, pin} -> pin
      _ -> nil
    end
  end

  @doc "Says whether a pin is the result of a run."
  @spec run_pin?(map(), term()) :: boolean()
  def run_pin?(board, id), do: match?(%{kind: :run}, selected_pin(board, id))

  @doc "Changes the board of this session."
  @spec change_board(Socket.t(), tuple()) :: {:ok, Socket.t()} | {:error, Error.t()}
  def change_board(socket, operation) do
    with {:ok, scope} <- Scope.verify(socket),
         {:ok, board} <- Sessions.change_board(scope.token, scope.room, operation) do
      {:ok,
       socket
       |> assign(scope: scope, board: board)
       |> revise_islands()}
    end
  end

  @doc "Refreshes, pauses, resumes, removes or opens a pin."
  @spec pin_action(Socket.t(), String.t(), term()) :: {:ok, Socket.t()} | {:error, Error.t()}
  def pin_action(socket, event, id) do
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

  @doc "Says whether the refresh that the user asked for worked."
  @spec report_pin_refresh(Socket.t(), String.t() | nil) :: Socket.t()
  def report_pin_refresh(socket, nil), do: socket

  def report_pin_refresh(socket, id) do
    case Board.fetch(socket.assigns.board, id) do
      {:ok, %{error: nil}} -> pin_notice(socket, "Metric refreshed.")
      {:ok, _} -> pin_notice(socket, "Refresh unavailable. Previous data retained.")
      {:error, _} -> socket
    end
  end

  @doc "Loads the pins again in the background, one time at once."
  @spec start_pin_refresh(Socket.t(), [map()], String.t() | nil) :: Socket.t()
  def start_pin_refresh(socket, pins, requested \\ nil)

  def start_pin_refresh(socket, [], _), do: socket

  def start_pin_refresh(%{assigns: %{pin_refresh: %{}}} = socket, _, requested) do
    if requested,
      do: push_event(socket, "wotex:pin-updated", %{message: "Another refresh is in progress."}),
      else: socket
  end

  def start_pin_refresh(socket, pins, requested) do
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
end
