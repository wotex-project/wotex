defmodule WotexLabWorkbenchWeb.Plugs.SessionToken do
  @moduledoc """
  Gives a new browser a session token.

  A token that is wrong or too old is kept, so that the page can say so. `/session/new` starts again.
  """

  @behaviour Plug

  import Plug.Conn

  alias WotexLabWorkbench.Sessions

  @key "workbench_token"

  @doc "The session key holding the token."
  @spec key() :: String.t()
  def key, do: @key

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(conn, _) do
    case get_session(conn, @key) do
      nil ->
        case Sessions.open() do
          {:ok, session} -> put_session(conn, @key, session.token)
          {:error, _} -> conn
        end

      _ ->
        conn
    end
  end
end
