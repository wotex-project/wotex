defmodule WotexLabWorkbench.Observability.Scrape do
  @moduledoc """
  Serves metrics to authorized readers in Prometheus text format.

  It answers only `GET /metrics`, with a token. Only the SHA-256 of the token is kept. Cookies and the
  session of a browser give no access.

  `WotexLabWorkbench.Observability.OperatorTransport` decides who can connect. There can be eight
  connections, each for one request, and a client that sends nothing for two seconds is disconnected.

  It is meant for the operator, not for tenants. It does not start the collection of metrics.
  """

  @behaviour Plug

  import Plug.Conn

  alias Wotex.Lab.{Error, Options}
  alias Wotex.Lab.Metrics.Exposition
  alias WotexLabWorkbench.Observability.{ExternalCollector, OperatorListener, OperatorTransport}

  @promex WotexLabWorkbench.Observability.PromEx
  @token ~r/\A[A-Za-z0-9_-]{43,128}\z/

  @doc "Admits an explicit decimal port and URL-safe token, returning only its digest."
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
  @spec child_spec(keyword() | {:external, keyword()}) :: Supervisor.child_spec()
  def child_spec(opts),
    do: %{id: __MODULE__, start: {__MODULE__, :start_link, [opts]}, type: :supervisor}

  @doc "Starts the bounded listener for its transport; port 0 explicitly requests an ephemeral port."
  @spec start_link(keyword() | {:external, keyword()}) ::
          Supervisor.on_start() | {:error, Error.t()}
  def start_link({:external, opts}) do
    with :ok <- ExternalCollector.validate([true], true, opts, false) do
      OperatorListener.start_link(
        __MODULE__,
        Keyword.update!(opts, :token_digest, &{:external, &1})
      )
    end
  end

  def start_link(opts) do
    with :ok <- validate(opts), do: OperatorListener.start_link(__MODULE__, opts)
  end

  @impl Plug
  def init({{:external, digest}, :local}) when is_binary(digest) and byte_size(digest) == 32,
    do: {:external, digest}

  def init(digest) when is_binary(digest) and byte_size(digest) == 32, do: {digest, :local}

  def init({digest, transport} = config) when is_binary(digest) and byte_size(digest) == 32 do
    case OperatorTransport.validate(transport) do
      :ok -> config
      {:error, _} -> raise(ArgumentError, "invalid scrape credential digest")
    end
  end

  def init(_), do: raise(ArgumentError, "invalid scrape credential digest")

  @impl Plug
  def call(conn, {:external, digest}), do: respond(conn, digest, :local, true)
  def call(conn, {digest, transport}), do: respond(conn, digest, transport, false)

  defp respond(conn, digest, transport, external?) do
    conn =
      conn
      |> put_resp_header("cache-control", "no-store")
      |> put_resp_header("x-content-type-options", "nosniff")
      |> put_resp_header("connection", "close")

    cond do
      not OperatorTransport.admitted_peer?(transport, conn.remote_ip) ->
        reply(conn, 403, "Forbidden\n")

      not authenticated?(conn, digest) ->
        conn
        |> put_resp_header("www-authenticate", "Bearer realm=\"operator-metrics\"")
        |> reply(401, "Unauthorized\n")

      conn.request_path != "/metrics" ->
        reply(conn, 404, "Not Found\n")

      conn.method != "GET" ->
        conn
        |> put_resp_header("allow", "GET")
        |> reply(405, "Method Not Allowed\n")

      not request?(conn) ->
        reply(conn, 400, "Bad Request\n")

      true ->
        scrape(conn, external?)
    end
  end

  defp request?(conn) do
    conn.query_string == "" and length(conn.req_headers) <= 16 and
      get_req_header(conn, "origin") == [] and get_req_header(conn, "transfer-encoding") == [] and
      get_req_header(conn, "expect") == [] and get_req_header(conn, "content-length") in [[], ["0"]]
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

  defp scrape(conn, external?) do
    case metrics(external?) do
      text when is_binary(text) and byte_size(text) <= 1_048_576 ->
        conn
        |> put_resp_header("content-type", Exposition.content_type())
        |> send_resp(200, text)
        |> halt()

      _ ->
        reply(conn, 503, "Service Unavailable\n")
    end
  end

  defp metrics(true) do
    with text when is_binary(text) <- metrics(false),
         {:ok, filtered} <- ExternalCollector.filter(text),
         do: filtered
  end

  defp metrics(false) do
    PromEx.get_metrics(@promex)
  catch
    :exit, _ -> :prom_ex_down
  end

  defp reply(conn, status, body) do
    conn
    |> put_resp_content_type("text/plain")
    |> send_resp(status, body)
    |> halt()
  end

  defp port?(port), do: is_integer(port) and (port == 0 or port in 1_024..65_535)

  defp token?(token),
    do: is_binary(token) and byte_size(token) in 43..128 and Regex.match?(@token, token)

  defp invalid,
    do: {:error, Error.new(:invalid_scrape, :metrics, "scrape port or credential is invalid")}
end
