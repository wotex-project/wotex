defmodule WotexLabWorkbenchWeb.WorkbenchLive.RoomCalls do
  @moduledoc """
  Calls the process of a room, and handles a room that has just stopped.

  Part of `WotexLabWorkbenchWeb.WorkbenchLive`, which receives the events.
  """

  alias Wotex.Lab.Error
  alias WotexLabWorkbench.Room

  @doc "Returns the metrics history of the room."
  @spec room_history(pid() | nil) :: {:ok, term()} | {:error, Error.t()}
  def room_history(room) do
    Room.history(room)
  catch
    :exit, _ -> {:error, Error.new(:history_unavailable, :metrics, "room history is unavailable")}
  end

  @doc "Calls `fun`, or returns `fallback` if the process has stopped."
  @spec safe((-> term()), term()) :: term()
  def safe(fun, fallback) do
    fun.()
  catch
    :exit, _ -> fallback
  end
end
