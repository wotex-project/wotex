defmodule WotexLabWorkbenchWeb.WorkbenchLive.Observations do
  @moduledoc """
  Keeps track of the Properties that this page observes.

  Part of `WotexLabWorkbenchWeb.WorkbenchLive`, which receives the events.
  """

  import Phoenix.Component, only: [assign: 3, update: 3]
  import WotexLabWorkbenchWeb.WorkbenchLive.RoomCalls, only: [safe: 2]

  alias Phoenix.LiveView.Socket
  alias Wotex.Lab.Error
  alias WotexLabWorkbench.Room

  @doc "Checks that a value is a number that a chart can show."
  @spec admit_reading(map()) :: {:ok, map()} | {:error, Error.t()}
  def admit_reading(%{value: value} = result)
      when is_number(value) and value >= -1.0e100 and value <= 1.0e100, do: {:ok, result}

  def admit_reading(_),
    do:
      {:error,
       Error.new(
         :invalid_property_reading,
         :things,
         "Reference Property requires a bounded numeric value"
       )}

  @doc "Adds the state and the time to a value."
  @spec receipt(map(), atom()) :: map()
  def receipt(result, state) do
    Map.merge(result, %{
      state: state,
      read_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      received_ms: System.monotonic_time(:millisecond)
    })
  end

  @doc "Stops observing one Property. Its last value stays on the page."
  @spec finish_observation(Socket.t(), String.t(), atom()) :: Socket.t()
  def finish_observation(socket, key, state) do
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

  @doc "Stops observing all Properties."
  @spec stop_observations(Socket.t()) :: Socket.t()
  def stop_observations(socket) do
    Enum.reduce(Map.keys(socket.assigns.observations), socket, &finish_observation(&2, &1, :paused))
  end

  @doc "Loads the Things again, if this is still the same room."
  @spec refresh_thing_stats(Socket.t(), term()) :: Socket.t()
  def refresh_thing_stats(%{assigns: %{scope: %{room: room}}} = socket, room) when is_pid(room) do
    if Process.alive?(room),
      do: assign(socket, :things, safe(fn -> Room.things(room) end, socket.assigns.things)),
      else: socket
  end

  def refresh_thing_stats(socket, _), do: socket
end
