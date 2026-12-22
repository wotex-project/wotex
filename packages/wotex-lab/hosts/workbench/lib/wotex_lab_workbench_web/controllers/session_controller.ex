defmodule WotexLabWorkbenchWeb.SessionController do
  @moduledoc """
  Starts again with a new session.

  It clears the cookie and opens the first page. The old room is not stopped at once; it ends when the
  old session expires.
  """

  use WotexLabWorkbenchWeb, :controller

  @doc "Clears the session and redirects to the workbench."
  @spec new(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def new(conn, _) do
    conn
    |> configure_session(drop: true)
    |> redirect(to: "/")
  end
end
