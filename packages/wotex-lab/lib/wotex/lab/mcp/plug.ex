# Compiled only when the optional Plug package is present; the stdio transport
# and the server core need no HTTP stack.
if Code.ensure_loaded?(Plug.Conn) do
  defmodule Wotex.Lab.MCP.Plug do
    @moduledoc """
    Offers the MCP server over HTTP.

    | Option | Meaning |
    | --- | --- |
    | `server` | From `Wotex.Lab.MCP.Server.new/1` |
    | `origins` | Which websites may use it. Others are refused |
    | `sessions` | A table from `sessions_table/0`, owned by your application |
    | `max_body_bytes` | Default 1 MiB |
    | `session_ttl_ms` | Default 30 minutes |

    | Request | Meaning |
    | --- | --- |
    | `POST` | One message. The first, `initialize`, returns an `Mcp-Session-Id` that all others need |
    | `DELETE` | End the session |
    | `GET` | Not supported, because the server sends nothing by itself |

    A second request in the same session at the same time gets status 409. Ending a session does not undo what already
    happened.

    This module does not check who the user is. Do that in front of it.
    """

    @behaviour Plug

    import Plug.Conn

    alias Wotex.Lab.MCP.{Jobs, Server}

    @max_body_bytes 1_048_576
    @session_ttl_ms 1_800_000

    @impl Plug
    def init(opts) do
      server = Keyword.fetch!(opts, :server)
      origins = Keyword.get(opts, :origins, [])
      sessions = Keyword.fetch!(opts, :sessions)
      true = (is_map(server) and is_list(origins) and is_reference(sessions)) or is_atom(sessions)

      %{
        server: server,
        origins: origins,
        sessions: sessions,
        max_body_bytes: Keyword.get(opts, :max_body_bytes, @max_body_bytes),
        session_ttl_ms: Keyword.get(opts, :session_ttl_ms, @session_ttl_ms)
      }
    end

    @doc "Creates the host-owned session table."
    @spec sessions_table() :: :ets.tid()
    def sessions_table, do: :ets.new(:wotex_lab_mcp_sessions, [:set, :public])

    @impl Plug
    def call(%Plug.Conn{method: "POST"} = conn, config) do
      with :ok <- origin(conn, config.origins),
           {:ok, body, conn} <- body(conn, config.max_body_bytes),
           {:ok, message} <- Wotex.JSON.decode(body, max_bytes: config.max_body_bytes) do
        dispatch(conn, config, message)
      else
        {:error, :origin} ->
          refuse(conn, 403, "origin not allowed")

        {:error, :too_large} ->
          refuse(conn, 413, "body exceeds the ceiling")

        {:error, _} ->
          reply(conn, 400, %{
            "jsonrpc" => "2.0",
            "id" => nil,
            "error" => %{"code" => -32_700, "message" => "body is not a JSON object"}
          })
      end
    end

    def call(%Plug.Conn{method: "DELETE"} = conn, config) do
      with :ok <- origin(conn, config.origins),
           [id] <- get_req_header(conn, "mcp-session-id") do
        :ets.delete(config.sessions, id)
        send_resp(conn, 204, "")
      else
        {:error, :origin} -> refuse(conn, 403, "origin not allowed")
        _ -> refuse(conn, 400, "mcp-session-id required")
      end
    end

    def call(conn, _), do: refuse(conn, 405, "only POST and DELETE are served")

    defp dispatch(conn, config, %{"method" => "initialize"} = message) do
      id = Base.url_encode64(:crypto.strong_rand_bytes(18), padding: false)
      base = %{config.server | session_key: if(config.server.jobs, do: Jobs.session_key())}
      {reply, state} = Server.handle(base, message)
      expire(config)

      :ets.insert(
        config.sessions,
        {id, state, System.monotonic_time(:millisecond) + config.session_ttl_ms}
      )

      conn
      |> put_resp_header("mcp-session-id", id)
      |> reply(200, reply)
    end

    defp dispatch(conn, config, message) do
      with [id] <- get_req_header(conn, "mcp-session-id"),
           {:ok, state, expires, lease} <- claim(config.sessions, id) do
        try do
          {reply, state} = Server.handle(state, message)

          if expires > System.monotonic_time(:millisecond) and
               replace(config.sessions, id, lease, expires, state) do
            if reply, do: reply(conn, 200, reply), else: send_resp(conn, 202, "")
          else
            refuse(conn, 404, "unknown or expired session; initialize first")
          end
        after
          # A raised callback must not release an old, unaccounted state.
          :ets.select_delete(config.sessions, [{{id, lease, expires}, [], [true]}])
        end
      else
        {:error, :busy} -> refuse(conn, 409, "session request in progress")
        _ -> refuse(conn, 404, "unknown or expired session; initialize first")
      end
    end

    defp claim(sessions, id) do
      now = System.monotonic_time(:millisecond)

      case :ets.lookup(sessions, id) do
        [{^id, state, expires}] when is_map(state) and expires > now ->
          lease = {:busy, make_ref()}

          if replace(sessions, id, state, expires, lease),
            do: {:ok, state, expires, lease},
            else: {:error, :busy}

        [{^id, {:busy, _}, expires}] when expires > now ->
          {:error, :busy}

        _ ->
          {:error, :unknown}
      end
    end

    defp replace(sessions, id, expected, expires, replacement) do
      :ets.select_replace(sessions, [
        {{id, :"$1", expires}, [{:==, :"$1", {:const, expected}}],
         [{:const, {id, replacement, expires}}]}
      ]) == 1
    end

    defp origin(conn, origins) do
      case get_req_header(conn, "origin") do
        [] -> :ok
        [origin] -> if origin in origins, do: :ok, else: {:error, :origin}
        _ -> {:error, :origin}
      end
    end

    defp body(conn, max) do
      case read_body(conn, length: max, read_length: max) do
        {:ok, body, conn} -> {:ok, body, conn}
        {:more, _, _} -> {:error, :too_large}
        {:error, _} -> {:error, :too_large}
      end
    end

    defp expire(config) do
      now = System.monotonic_time(:millisecond)
      :ets.select_delete(config.sessions, [{{:_, :_, :"$1"}, [{:<, :"$1", now}], [true]}])
    end

    defp reply(conn, status, payload) do
      {:ok, json} = Wotex.JSON.encode(payload)

      conn
      |> put_resp_content_type("application/json")
      |> send_resp(status, json)
    end

    defp refuse(conn, status, message) do
      conn
      |> put_resp_content_type("application/json")
      |> send_resp(status, ~s({"error":"#{message}"}))
    end
  end
end
