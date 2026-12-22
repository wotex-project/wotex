defmodule WotexLabWorkbenchWeb.WorkbenchLive.Selection do
  @moduledoc """
  Opens what the user selects on the board.

  Part of `WotexLabWorkbenchWeb.WorkbenchLive`, which receives the events.
  """

  import Phoenix.Component, only: [assign: 2, assign: 3]
  import Phoenix.LiveView, only: [push_patch: 2]
  import WotexLabWorkbenchWeb.WorkbenchLive.RoomState, only: [refresh: 1, revise_islands: 1]

  alias Phoenix.LiveView.Socket
  alias Plug.Conn.Query
  alias Wotex.Lab.Error
  alias WotexLabWorkbench.{Board, Canvas, Sessions}
  alias WotexLabWorkbenchWeb.Scope

  @doc "Opens a Thing, run or pin."
  @spec select_canvas_node(Socket.t(), term()) :: {:ok, Socket.t()} | :error | {:error, Error.t()}
  def select_canvas_node(socket, "pin-" <> _ = id) do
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

  def select_canvas_node(socket, id) when is_binary(id) do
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

  def select_canvas_node(_, _), do: :error

  @doc "Opens one of the tools of the board."
  @spec open_canvas_tool(Socket.t(), term()) :: {:ok, Socket.t()} | :error | {:error, Error.t()}
  def open_canvas_tool(socket, tool) when tool in ~w(add connections experiments metrics) do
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

  def open_canvas_tool(_, _), do: :error

  @doc "Lists the IDs of everything on the board."
  @spec canvas_ids(Socket.t()) :: [String.t()]
  def canvas_ids(socket) do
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
end
