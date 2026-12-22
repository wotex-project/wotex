defmodule WotexLabWorkbench.Observability.Otlp do
  @moduledoc """
  Sends traces and errors to GreptimeDB with OpenTelemetry.

  `configure/2` is for `http://127.0.0.1:<port>/v1/otlp`. `configure_hosted/4` is for another computer
  over HTTPS; its audience must be the origin of the address. `child_options/1` returns the options
  for `Wotex.Lab.Otlp.Exporter`. It sends every five seconds and keeps at most 512 records of each
  kind.

  The traces are from all sessions. They contain only fixed words, no values or names of Things.

  For another computer, the token is read from `WOTEX_LAB_OTLP_TOKEN` for each request and not kept. If
  it is the same as a token for queries or administration, the records are lost with
  `credential_unavailable`. `Wotex.Lab.Metrics.ReqSink` refuses private addresses and checks the
  certificate.

  Metrics do not need to be on. The settings are in the operations page of the Workbench.
  """

  alias Wotex.Lab.{Error, Options}
  alias Wotex.Lab.Metrics.{ReqSink, Retention}
  alias Wotex.Lab.Otlp.GreptimeSink

  @keys [:url, :database, :profile, :audience, :tls_ca_certfile]
  @credential_env "WOTEX_LAB_OTLP_TOKEN"
  @query_credentials ~w(WOTEX_LAB_GREPTIME_QUERY_TOKEN WOTEX_LAB_GREPTIME_ADMIN_TOKEN
                        WOTEX_LAB_METRICS_TOKEN WOTEX_LAB_METRICS_QUERY_TOKEN)
  @token ~r/\A[A-Za-z0-9_-]{43,128}\z/

  @doc "Admits the local receiver base URL and an optional database."
  @spec configure(term(), term()) :: {:ok, keyword()} | {:error, Error.t()}
  def configure(url, database) do
    options = [url: url, database: database]
    with :ok <- validate(options), do: {:ok, options}
  end

  @doc "Admits an authenticated hosted HTTPS receiver, its exact audience, a database and a CA file."
  @spec configure_hosted(term(), term(), term(), term()) :: {:ok, keyword()} | {:error, Error.t()}
  def configure_hosted(url, audience, database, tls_ca_certfile \\ nil) do
    options = [
      url: url,
      database: database,
      profile: :hosted,
      audience: audience,
      tls_ca_certfile: tls_ca_certfile
    ]

    with :ok <- validate(options), do: {:ok, options}
  end

  @doc "Validates closed activation options without opening a connection."
  @spec validate(term()) :: :ok | {:error, Error.t()}
  def validate(opts) when is_list(opts) do
    with :ok <- Options.validate(opts, @keys),
         true <- Keyword.has_key?(opts, :url) and Keyword.has_key?(opts, :database),
         true <- destination?(opts),
         true <- database?(Keyword.fetch!(opts, :database)) do
      :ok
    else
      _ -> invalid()
    end
  end

  def validate(_), do: invalid()

  @doc "The exporter options for validated activation options."
  @spec child_options(keyword()) :: keyword()
  def child_options(opts) do
    :ok = validate(opts)

    {:ok, sink} =
      opts
      |> sink_config()
      |> Map.merge(%{
        url: Keyword.fetch!(opts, :url),
        database: Keyword.fetch!(opts, :database),
        receive_timeout: 5_000,
        connect_timeout: 5_000
      })
      |> GreptimeSink.new()

    [
      id: "workbench",
      name: __MODULE__.Exporter,
      sink: sink,
      service_instance: "workbench",
      interval_ms: 5_000,
      max_buffer: 512,
      max_batch: 256,
      deadline_ms: 5_000
    ]
  end

  @doc false
  @spec lookup_credential() :: {:ok, ReqSink.credential()} | :error
  def lookup_credential do
    with {:ok, token} <- System.fetch_env(@credential_env),
         true <- Regex.match?(@token, token),
         false <- Enum.any?(@query_credentials, &(System.get_env(&1) == token)) do
      {:ok, {:bearer, token}}
    else
      _ -> :error
    end
  end

  defp sink_config(opts) do
    case Keyword.get(opts, :profile, :local) do
      :local ->
        %{}

      :hosted ->
        %{
          profile: :hosted,
          audience: Keyword.fetch!(opts, :audience),
          tls_ca_certfile: Keyword.get(opts, :tls_ca_certfile),
          credential: &__MODULE__.lookup_credential/0
        }
    end
  end

  defp destination?(opts) do
    case Keyword.get(opts, :profile, :local) do
      :local ->
        is_nil(Keyword.get(opts, :audience)) and is_nil(Keyword.get(opts, :tls_ca_certfile)) and
          url?(Keyword.fetch!(opts, :url))

      :hosted ->
        ca?(Keyword.get(opts, :tls_ca_certfile)) and
          hosted?(Keyword.fetch!(opts, :url), Keyword.get(opts, :audience))

      _ ->
        false
    end
  end

  defp url?(url) when is_binary(url) and byte_size(url) <= 64,
    do: Regex.match?(~r/\Ahttp:\/\/127\.0\.0\.1:[1-9][0-9]{0,4}\/v1\/otlp\z/, url) and port?(url)

  defp url?(_), do: false

  defp port?(url) do
    [_, port] = Regex.run(~r/:([0-9]+)\/v1\/otlp\z/, url)
    String.to_integer(port) <= 65_535
  end

  defp hosted?(url, audience)
       when is_binary(url) and byte_size(url) in 1..2_048 and is_binary(audience) and
              byte_size(audience) in 1..2_048 do
    with {:ok,
          %URI{scheme: "https", path: "/v1/otlp", query: nil, fragment: nil, userinfo: nil} =
            uri} <- URI.new(url),
         {:ok, %URI{scheme: "https", path: nil, query: nil, fragment: nil, userinfo: nil} = origin} <-
           URI.new(audience),
         true <- is_binary(uri.host) and uri.host != "" do
      {uri.host, uri.port} == {origin.host, origin.port}
    else
      _ -> false
    end
  end

  defp hosted?(_, _), do: false

  defp ca?(nil), do: true
  defp ca?(path), do: is_binary(path) and byte_size(path) in 1..2_048

  defp database?(nil), do: true
  defp database?(database), do: match?({:ok, _}, Retention.database(database))

  defp invalid,
    do:
      {:error,
       Error.new(:invalid_otlp_export, :construction, "OTLP export configuration is invalid")}
end
