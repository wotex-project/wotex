defmodule WotexLabWorkbenchWeb.WorkbenchLive.SavedView do
  @moduledoc """
  Keeps the page while the user reads the documentation.

  Part of `WotexLabWorkbenchWeb.WorkbenchLive`, which receives the events.
  """

  import Phoenix.Component, only: [assign: 2, assign: 3]
  import Phoenix.LiveView, only: [connected?: 1]

  import WotexLabWorkbenchWeb.WorkbenchLive.Investigations,
    only: [cancel_investigation_on_navigation: 1, investigation_state: 0]

  import WotexLabWorkbenchWeb.WorkbenchLive.Observations, only: [stop_observations: 1]

  alias Phoenix.LiveView.Socket
  alias Wotex.Lab.Error
  alias WotexLabWorkbench.{Sessions, ThingReadings}
  alias WotexLabWorkbenchWeb.Scope

  @doc "Saves what is on the page, before the documentation opens."
  @spec retain_presentation(Socket.t(), term(), term()) :: {:ok, Socket.t()} | {:error, Error.t()}
  def retain_presentation(socket, layout, selection) do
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

  @doc "Puts the saved page back. It can be used once."
  @spec restore_presentation(Socket.t()) :: Socket.t()
  def restore_presentation(%{assigns: %{scope: %{token: token, room: room}}} = socket) do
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

  def restore_presentation(socket), do: socket

  @doc "Returns the path of an address, or `/` if it is not a page of the Workbench."
  @spec workbench_path(String.t()) :: String.t()
  def workbench_path(url) do
    uri = URI.parse(url)
    path = uri.path <> if(uri.query, do: "?" <> uri.query, else: "")
    if WotexLabWorkbench.Presentation.path?(path), do: path, else: "/"
  end
end
