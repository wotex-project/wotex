defmodule WotexLabWorkbenchWeb.WorkbenchLive.ThingOperations do
  @moduledoc """
  Reads and observes the Properties of a Thing.

  Part of `WotexLabWorkbenchWeb.WorkbenchLive`, which receives the events.
  """

  import Phoenix.Component, only: [assign: 3, update: 3]
  import Phoenix.LiveView, only: [push_event: 3]
  import WotexLabWorkbenchWeb.Components.ThingsView, only: [property_error_text: 1]
  import WotexLabWorkbenchWeb.WorkbenchLive.Feedback, only: [deny: 2, error_flash: 2]

  import WotexLabWorkbenchWeb.WorkbenchLive.Observations,
    only: [
      admit_reading: 1,
      finish_observation: 3,
      receipt: 2,
      refresh_thing_stats: 2,
      stop_observations: 1
    ]

  import WotexLabWorkbenchWeb.WorkbenchLive.RoomState, only: [refresh: 1, revise_islands: 1]
  import WotexLabWorkbenchWeb.WorkbenchLive.Selection, only: [select_canvas_node: 2]

  alias Phoenix.LiveView.Socket
  alias Wotex.Lab.Error
  alias WotexLabWorkbench.{Canvas, Room, ThingProperties, ThingReadings}
  alias WotexLabWorkbenchWeb.Scope

  @doc "Reads, observes or pauses, and shows the result."
  @spec handle_thing_operation(Socket.t(), String.t(), String.t(), String.t()) ::
          {:noreply, Socket.t()}
  def handle_thing_operation(socket, operation, thing, property) do
    case thing_operation(socket, operation, thing, property) do
      {:ok, socket} -> {:noreply, revise_islands(socket)}
      {:error, error} -> {:noreply, property_failure(socket, operation, thing, property, error)}
    end
  end

  @doc "Reads, observes or pauses, if the Property allows it."
  @spec thing_operation(Socket.t(), String.t(), String.t(), String.t() | nil) ::
          {:ok, Socket.t()} | {:error, Error.t()}
  def thing_operation(socket, operation, key, name) do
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

  @doc "Shows an error at the Property where it happened."
  @spec property_failure(Socket.t(), String.t(), String.t(), String.t() | nil, term()) :: Socket.t()
  def property_failure(socket, operation, key, name, %{code: code} = error)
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

  def property_failure(socket, _, _, _, error) do
    case Scope.verify(socket) do
      {:ok, scope} -> error_flash(assign(socket, :scope, scope), error)
      {:error, denied} -> deny(socket, denied)
    end
  end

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

  @doc "Handles a new value, or the end of observing."
  @spec receive_observation(Socket.t(), String.t(), map(), term()) :: {:noreply, Socket.t()}
  def receive_observation(socket, key, watch, event) do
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
end
