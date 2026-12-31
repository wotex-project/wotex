defmodule WotexLabWorkbenchWeb.DocumentationLive do
  @moduledoc "Public, inert LiveView presentation of the release-built documentation site."

  use WotexLabWorkbenchWeb, :live_view

  alias WotexLabWorkbench.{Documentation, Sessions}
  alias WotexLabWorkbenchWeb.{DocumentationComponents, Plugs.SessionToken}

  @impl Phoenix.LiveView
  def mount(params, session, socket) do
    route = route(params)
    socket = assign(socket, :return_path, return_path(session))

    case Documentation.for_reader(route) do
      {:ok, site, page} -> {:ok, assign(socket, site: site, page: page)}
      {:redirect, target} -> {:ok, push_navigate(socket, to: target)}
      {:error, _} -> {:ok, assign(socket, site: nil, page: nil)}
    end
  end

  @impl Phoenix.LiveView
  def render(assigns) do
    ~H"""
    <DocumentationComponents.reader site={@site} page={@page} return_path={@return_path} />
    """
  end

  defp return_path(session) do
    case Sessions.presentation(Map.get(session, SessionToken.key()), :read) do
      {:ok, %{path: path}} -> path
      _ -> "/"
    end
  end

  defp route(%{"path" => segments}) when is_list(segments) do
    case Enum.reject(segments, &(&1 == "")) do
      [] -> "/docs/"
      path -> "/docs/" <> Enum.join(path, "/") <> "/"
    end
  end

  defp route(_), do: "/docs/"
end
