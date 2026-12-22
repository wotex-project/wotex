defmodule WotexLabWorkbenchWeb.WorkbenchLive.Feedback do
  @moduledoc """
  Shows errors to the user.

  Part of `WotexLabWorkbenchWeb.WorkbenchLive`, which receives the events.
  """

  import Phoenix.Component, only: [assign: 2, assign: 3]
  import Phoenix.LiveView, only: [push_event: 3, put_flash: 3]
  import WotexLabWorkbenchWeb.WorkbenchLive.Observations, only: [stop_observations: 1]

  alias Phoenix.LiveView.Socket
  alias Wotex.Lab.Error
  alias WotexLabWorkbenchWeb.Scope

  @doc "Tells a screen reader what a form about metrics did."
  @spec measurement_notice(Socket.t(), String.t(), String.t()) :: Socket.t()
  def measurement_notice(socket, form_id, message),
    do: push_event(socket, "wotex:measurement:#{form_id}", %{message: message})

  @doc "Closes the page because the session is not valid any more."
  @spec deny(Socket.t(), Error.t()) :: Socket.t()
  def deny(socket, %Error{code: code}) do
    socket
    |> stop_observations()
    |> assign(scope: nil, denied: Atom.to_string(code))
  end

  @doc "Shows an error at the top of the page."
  @spec error_flash(Socket.t(), term()) :: Socket.t()
  def error_flash(%{assigns: %{canvas_selection: "import"}} = socket, %Error{code: code})
      when code in [:td_rejected, :td_too_large],
      do: assign(socket, :registration, code)

  def error_flash(socket, %Error{} = error),
    do: put_flash(socket, :error, "#{error.code}: #{error.message}")

  def error_flash(socket, other),
    do: put_flash(socket, :error, "operation failed: #{inspect(other, limit: 4)}")

  @doc "Shows an error, or closes the page if the session is not valid any more."
  @spec reject_event(Socket.t(), term()) :: {:noreply, Socket.t()}
  def reject_event(socket, %Error{code: :session_unavailable} = error),
    do: {:noreply, deny(socket, error)}

  def reject_event(socket, error) do
    case Scope.verify(socket) do
      {:ok, scope} -> {:noreply, error_flash(assign(socket, :scope, scope), error)}
      {:error, denied} -> {:noreply, deny(socket, denied)}
    end
  end
end
