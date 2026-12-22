defmodule WotexLabWorkbench.Observability.QueryListener do
  @moduledoc """
  The port where a program can query the metrics.

  | Request | Reads |
  | --- | --- |
  | `POST /query` | The history in memory |
  | `POST /durable/query` | GreptimeDB |

  It needs its own token; the one of the Prometheus port does not work. Only its SHA-256 is kept. The
  body is a `Wotex.Lab.Metrics.Request` in JSON, of at most 8,192 bytes. The caller cannot choose the
  instance or database.

  A query covers at most six hours, 2,000 points and 256 KiB. After 2.25 seconds the answer is an
  error. There can be eight connections, each for one request.

  | Status | Cause |
  | --- | --- |
  | 400, 413, 415 | Wrong, too large or not JSON |
  | 401, 403 | Wrong token, or an address that is not permitted |
  | 404, 405 | Wrong path or method |
  | 409 | The clock was set back |
  | 422 | A query that is not possible or too large |
  | 429 | Too many queries at once |
  | 502 | GreptimeDB refused the query or gave an unexpected answer |
  | 503, 504 | Not available, or too slow |

  `WotexLabWorkbench.Observability.OperatorTransport` decides who can connect. This port is for the
  operator, not for tenants.
  """

  @behaviour Plug

  import Plug.Conn

  alias Wotex.Lab.{Error, Options}
  alias Wotex.Lab.Metrics.Gateway
  alias WotexLabWorkbench.JsonValue

  alias WotexLabWorkbench.Observability.{
    Inspection,
    OperatorListener,
    OperatorTransport,
    QueryStatus
  }

  @token ~r/\A[A-Za-z0-9_-]{43,128}\z/
  @max_body_bytes 8_192
  @sources %{"/query" => :history, "/durable/query" => :durable}
  @max_response_bytes 1_048_576
  @limits %{
    range_ms: 6 * 60 * 60 * 1_000,
    min_step_ms: 5_000,
    points: 2_000,
    output_bytes: 262_144,
    deadline_ms: 2_000,
    concurrent: 1
  }

  @doc "Admits an explicit decimal port and URL-safe query token, returning only its digest."
  @spec configure(term(), term()) :: {:ok, keyword()} | {:error, Error.t()}
  def configure(port, token) when is_binary(port) and byte_size(port) in 1..5 do
    with true <- Regex.match?(~r/\A[0-9]+\z/, port),
         {number, ""} <- Integer.parse(port),
         true <- port?(number) and token?(token) do
      {:ok, [port: number, token_digest: :crypto.hash(:sha256, token)]}
    else
      _ -> invalid()
    end
  end

  def configure(_, _), do: invalid()

  @doc "Validates closed listener options without opening a socket."
  @spec validate(keyword()) :: :ok | {:error, Error.t()}
  def validate(opts) do
    with :ok <- Options.validate(opts, [:port, :token_digest, :transport]),
         :ok <- OperatorTransport.validate(Keyword.get(opts, :transport, :local)),
         true <- port?(Keyword.get(opts, :port)),
         digest when is_binary(digest) and byte_size(digest) == 32 <-
           Keyword.get(opts, :token_digest) do
      :ok
    else
      _ -> invalid()
    end
  end

  @doc false
  @spec child_spec(keyword()) :: Supervisor.child_spec()
  def child_spec(opts),
    do: %{id: __MODULE__, start: {__MODULE__, :start_link, [opts]}, type: :supervisor}

  @doc "Starts the bounded listener for its transport; port 0 explicitly requests an ephemeral port."
  @spec start_link(keyword()) :: Supervisor.on_start() | {:error, Error.t()}
  def start_link(opts) do
    with :ok <- validate(opts), do: OperatorListener.start_link(__MODULE__, opts)
  end

  @impl Plug
  def init(digest) when is_binary(digest) and byte_size(digest) == 32, do: {digest, :local}

  def init({digest, transport} = config) when is_binary(digest) and byte_size(digest) == 32 do
    case OperatorTransport.validate(transport) do
      :ok -> config
      {:error, _} -> raise(ArgumentError, "invalid metric query credential digest")
    end
  end

  def init(_), do: raise(ArgumentError, "invalid metric query credential digest")

  @impl Plug
  def call(conn, {digest, transport}) do
    conn =
      conn
      |> put_resp_header("cache-control", "no-store")
      |> put_resp_header("x-content-type-options", "nosniff")
      |> put_resp_header("connection", "close")

    cond do
      not OperatorTransport.admitted_peer?(transport, conn.remote_ip) ->
        refuse(conn, 403, :forbidden, "only the loopback operator may query")

      not authenticated?(conn, digest) ->
        conn
        |> put_resp_header("www-authenticate", "Bearer realm=\"operator-metric-query\"")
        |> refuse(401, :unauthorized, "query credential is required")

      not Map.has_key?(@sources, conn.request_path) ->
        refuse(conn, 404, :not_found, "only /query and /durable/query are served")

      conn.method != "POST" ->
        conn
        |> put_resp_header("allow", "POST")
        |> refuse(405, :method_not_allowed, "only POST is served")

      content_length(conn) == :too_large ->
        refuse(conn, 413, :body_too_large, "body exceeds #{@max_body_bytes} bytes")

      not request?(conn) ->
        refuse(conn, 400, :invalid_request, "request framing is not admitted")

      not json?(conn) ->
        refuse(conn, 415, :unsupported_media_type, "queries accept application/json only")

      true ->
        query(conn)
    end
  end

  defp request?(conn) do
    conn.query_string == "" and length(conn.req_headers) <= 16 and
      get_req_header(conn, "origin") == [] and get_req_header(conn, "transfer-encoding") == [] and
      get_req_header(conn, "expect") == [] and content_length(conn) == :ok
  end

  defp content_length(conn) do
    with [length] <- get_req_header(conn, "content-length"),
         true <- Regex.match?(~r/\A[1-9][0-9]{0,15}\z/, length) do
      if String.to_integer(length) <= @max_body_bytes, do: :ok, else: :too_large
    else
      _ -> :invalid
    end
  end

  defp json?(conn) do
    with [content_type] <- get_req_header(conn, "content-type"),
         {:ok, "application", "json", _} <- Plug.Conn.Utils.media_type(content_type) do
      true
    else
      _ -> false
    end
  end

  defp authenticated?(conn, digest) do
    case get_req_header(conn, "authorization") do
      [<<scheme::binary-size(6), " ", token::binary>>] when byte_size(token) <= 128 ->
        Regex.match?(~r/\Abearer\z/i, scheme) and token?(token) and
          Plug.Crypto.secure_compare(:crypto.hash(:sha256, token), digest)

      _ ->
        false
    end
  end

  defp query(conn) do
    options = [length: @max_body_bytes, read_length: @max_body_bytes, read_timeout: 2_000]

    case read_body(conn, options) do
      {:ok, body, conn} ->
        case Jason.decode(body) do
          {:ok, request} when is_map(request) ->
            answer(conn, Map.fetch!(@sources, conn.request_path), request)

          _ ->
            refuse(conn, 400, :invalid_request, "body is not a JSON object")
        end

      _ ->
        refuse(conn, 400, :invalid_request, "body could not be read")
    end
  end

  defp answer(conn, source, request) do
    case Inspection.open(source: source, ttl_ms: 3_000, max_calls: 1, query_limits: @limits) do
      {:ok, gateway} ->
        monitor = Process.monitor(gateway)

        try do
          conn |> respond(await(gateway, monitor, Gateway.query(gateway, request)))
        after
          _ = Gateway.revoke(gateway)
          Process.demonitor(monitor, [:flush])
          flush(gateway)
        end

      {:error, error} ->
        failure(conn, error)
    end
  end

  defp await(_, _, {:error, error}), do: {:error, error}

  defp await(gateway, monitor, {:ok, reference}) do
    receive do
      {:metric_query, ^gateway, ^reference, result} -> result
      {:DOWN, ^monitor, :process, ^gateway, _} -> {:error, unavailable()}
    after
      @limits.deadline_ms + 250 ->
        _ = Gateway.cancel(gateway, reference)
        {:error, Error.new(:deadline_exceeded, :query, "query deadline passed")}
    end
  end

  defp respond(conn, {:ok, answer}) do
    case Jason.encode(JsonValue.from(answer)) do
      {:ok, encoded} when byte_size(encoded) <= @max_response_bytes ->
        conn
        |> put_resp_content_type("application/json")
        |> send_resp(200, encoded)
        |> halt()

      _ ->
        refuse(conn, 422, :output_too_large, "answer exceeds the response ceiling")
    end
  end

  defp respond(conn, {:error, %Error{} = error}), do: failure(conn, error)

  defp failure(conn, %Error{code: code, phase: phase, message: message}),
    do: send_error(conn, QueryStatus.for_code(code), code, phase, message)

  defp refuse(conn, status, code, message),
    do: send_error(conn, status, code, :query_binding, message)

  defp send_error(conn, status, code, phase, message) do
    body =
      Jason.encode!(%{
        "code" => Atom.to_string(code),
        "phase" => Atom.to_string(phase),
        "message" => message
      })

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(status, body)
    |> halt()
  end

  defp flush(gateway) do
    receive do
      {:metric_query, ^gateway, _, _} -> flush(gateway)
    after
      0 -> :ok
    end
  end

  defp unavailable, do: Error.new(:history_unavailable, :query, "metric history is unavailable")

  defp port?(port), do: is_integer(port) and (port == 0 or port in 1_024..65_535)

  defp token?(token),
    do: is_binary(token) and byte_size(token) in 43..128 and Regex.match?(@token, token)

  defp invalid,
    do:
      {:error,
       Error.new(:invalid_metrics_query, :metrics, "query listener port or credential is invalid")}
end
