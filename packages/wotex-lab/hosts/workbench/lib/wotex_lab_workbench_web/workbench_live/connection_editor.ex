defmodule WotexLabWorkbenchWeb.WorkbenchLive.ConnectionEditor do
  @moduledoc """
  The form to connect a Thing to a scenario.

  Part of `WotexLabWorkbenchWeb.WorkbenchLive`, which receives the events.
  """

  import Phoenix.Component, only: [assign: 2, assign: 3]
  import Phoenix.LiveView, only: [push_patch: 2, put_flash: 3]
  import WotexLabWorkbenchWeb.WorkbenchLive.Drafts, only: [draft_entry?: 3]
  import WotexLabWorkbenchWeb.WorkbenchLive.Feedback, only: [deny: 2]

  import WotexLabWorkbenchWeb.WorkbenchLive.RoomState,
    only: [load_connections: 1, refresh: 1, revise_islands: 1]

  alias Phoenix.LiveView.Socket
  alias Wotex.Lab.Error
  alias WotexLabWorkbench.{Connections, Room}
  alias WotexLabWorkbenchWeb.Scope

  @doc "Opens the form for one port. With `:retain`, earlier input for that port stays."
  @spec edit_connection(Socket.t(), term(), atom()) :: {:ok, Socket.t()} | {:error, Error.t()}
  def edit_connection(socket, port, mode) do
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

  @doc "Removes the fields that the browser adds to a form."
  @spec connection_form(term()) :: term()
  def connection_form(raw) when is_map(raw) and not is_struct(raw) do
    fields = Map.new(~w(affordance port revision thing), &{&1, true})

    if map_size(raw) <= 8 and Enum.all?(raw, &draft_entry?(&1, fields, raw)),
      do: Map.take(raw, Map.keys(fields)),
      else: raw
  end

  def connection_form(raw), do: raw

  @doc "Chooses a matching affordance after the user chose another Thing."
  @spec connection_choice(map(), term(), [map()]) :: map()
  def connection_choice(raw, ["connection", "thing"], things) do
    options = Enum.filter(Connections.options(things, raw["port"]), &(&1.thing == raw["thing"]))

    case Enum.find(options, &(&1.affordance == raw["affordance"])) || List.first(options) do
      nil -> raw
      option -> Map.put(raw, "affordance", option.affordance)
    end
  end

  def connection_choice(raw, _, _), do: raw

  @doc "Saves or removes a connection."
  @spec configure_connection(Socket.t(), :apply | :remove, term()) :: {:noreply, Socket.t()}
  def configure_connection(socket, operation, raw) do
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

  @doc "Shows an error in the form."
  @spec connection_failure(Socket.t(), Error.t()) :: {:noreply, Socket.t()}
  def connection_failure(socket, error) do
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

  @doc "The error for a form that cannot be read."
  @spec connection_error() :: Error.t()
  def connection_error,
    do: Error.new(:invalid_connection, :connections, "Connection parameters are malformed")

  @doc "The port to go back to when the form closes."
  @spec connection_focus(Socket.t()) :: String.t() | nil
  def connection_focus(%{assigns: %{connection_draft: %{"port" => port}}}), do: port

  def connection_focus(_), do: nil
end
