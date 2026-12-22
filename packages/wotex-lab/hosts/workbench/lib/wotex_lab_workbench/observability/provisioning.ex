defmodule WotexLabWorkbench.Observability.Provisioning do
  @moduledoc """
  Creates the database in GreptimeDB and sets how long it keeps metrics.

  An operator calls this, for example from IEx. The Workbench never does. You can call it again to
  change the time. It returns the time that GreptimeDB reports, not the one that you asked for.

  | Function | Server |
  | --- | --- |
  | `provision/2` | `http://127.0.0.1:<port>`, without a token |
  | `provision_hosted/2` | HTTPS on another computer |

  For another computer, the token is read from `WOTEX_LAB_GREPTIME_ADMIN_TOKEN` for each statement and
  not kept. It must differ from the other tokens of the Workbench, so that none of them can change the
  database. Without a valid token, the result is `credential_unavailable` and nothing is sent. The
  connection goes through `Wotex.Lab.Metrics.ReqSink`, which refuses private addresses.

  Each statement may take five seconds and is not tried again. An answer over 64 KiB is an error.

  The exporter and reader do not use the new database by themselves. Set their `:database` option.
  """

  alias Wotex.Lab.{Error, Options}
  alias Wotex.Lab.Metrics.{ReqSink, Retention}

  @max_response_bytes 65_536
  @timeout_ms 5_000
  @credential_env "WOTEX_LAB_GREPTIME_ADMIN_TOKEN"
  @other_credentials ~w(WOTEX_LAB_GREPTIME_TOKEN WOTEX_LAB_GREPTIME_QUERY_TOKEN WOTEX_LAB_OTLP_TOKEN
                        WOTEX_LAB_METRICS_TOKEN WOTEX_LAB_METRICS_QUERY_TOKEN)
  @token ~r/\A[A-Za-z0-9_-]{43,128}\z/
  @form [{"content-type", "application/x-www-form-urlencoded"}]

  @doc "Provisions `:database` with the optional `:ttl` (default `7d`) at a loopback receiver."
  @spec provision(term(), keyword()) :: {:ok, map()} | {:error, Error.t()}
  def provision(url, opts) do
    with {:ok, base} <- base_url(url),
         {:ok, plan} <- Retention.plan(opts) do
      Retention.provision(plan, &execute(base, &1))
    end
  end

  @doc "Provisions `:database` and `:ttl` at a hosted HTTPS origin with the administrative credential."
  @spec provision_hosted(term(), keyword()) :: {:ok, map()} | {:error, Error.t()}
  def provision_hosted(origin, opts) when is_list(opts) do
    with :ok <- Options.validate(opts, [:database, :ttl, :tls_ca_certfile]),
         true <- origin?(origin) and ca?(Keyword.get(opts, :tls_ca_certfile)),
         {:ok, plan} <- Retention.plan(Keyword.delete(opts, :tls_ca_certfile)),
         {:ok, _} <- lookup_credential() do
      config = %{
        url: origin <> "/v1/sql?db=public",
        profile: :hosted,
        audience: origin,
        tls_ca_certfile: Keyword.get(opts, :tls_ca_certfile),
        receive_timeout: @timeout_ms,
        connect_timeout: @timeout_ms,
        max_response_bytes: @max_response_bytes
      }

      Retention.provision(plan, &execute_hosted(config, &1))
    else
      :error -> credential_unavailable()
      {:error, %Error{code: :invalid_retention}} = error -> error
      _ -> invalid()
    end
  end

  def provision_hosted(_, _), do: invalid()

  @doc false
  @spec lookup_credential() :: {:ok, ReqSink.credential()} | :error
  def lookup_credential do
    with {:ok, token} <- System.fetch_env(@credential_env),
         true <- Regex.match?(@token, token),
         false <- Enum.any?(@other_credentials, &(System.get_env(&1) == token)) do
      {:ok, {:bearer, token}}
    else
      _ -> :error
    end
  end

  defp base_url(url) when is_binary(url) and byte_size(url) in 1..64 do
    with [_, port] <- Regex.run(~r/\Ahttp:\/\/127\.0\.0\.1:([1-9][0-9]{0,4})\/?\z/, url),
         port = String.to_integer(port),
         true <- port <= 65_535 do
      {:ok, "http://127.0.0.1:#{port}"}
    else
      _ -> invalid()
    end
  end

  defp base_url(_), do: invalid()

  defp execute(base, statement) do
    [
      method: :post,
      url: base <> "/v1/sql?db=public",
      form: [sql: statement],
      redirect: false,
      retry: false,
      decode_body: false,
      receive_timeout: @timeout_ms,
      connect_options: [timeout: @timeout_ms],
      into: &collect/2
    ]
    |> Req.request()
    |> decode()
  end

  defp execute_hosted(config, statement) do
    with {:ok, credential} <- lookup_credential(),
         {:ok, %{body: body}} <-
           ReqSink.write(
             %{body: URI.encode_query(sql: statement), headers: @form},
             credential,
             config
           ) do
      decode({:ok, %{body: body}})
    else
      _ -> {:error, :unavailable}
    end
  end

  defp collect({:data, data}, {request, %{body: body} = response}) when is_binary(body) do
    if byte_size(body) + byte_size(data) > @max_response_bytes,
      do: {:halt, {request, %{response | body: :too_large}}},
      else: {:cont, {request, %{response | body: body <> data}}}
  end

  defp collect({:data, _}, accumulator), do: {:halt, accumulator}

  defp decode({:ok, %{body: body}}) when is_binary(body) do
    case Jason.decode(body) do
      {:ok, decoded} when is_map(decoded) -> {:ok, decoded}
      _ -> {:error, :invalid_response}
    end
  end

  defp decode(_), do: {:error, :unavailable}

  defp origin?(origin) when is_binary(origin) and byte_size(origin) in 1..2_048 do
    case URI.new(origin) do
      {:ok, %URI{scheme: "https", host: host, path: nil, query: nil, fragment: nil, userinfo: nil}} ->
        is_binary(host) and host != ""

      _ ->
        false
    end
  end

  defp origin?(_), do: false

  defp ca?(nil), do: true
  defp ca?(path), do: is_binary(path) and byte_size(path) in 1..2_048

  defp credential_unavailable,
    do:
      {:error,
       Error.new(
         :credential_unavailable,
         :construction,
         "the administrative receiver credential is unavailable"
       )}

  defp invalid,
    do:
      {:error,
       Error.new(:invalid_retention, :construction, "receiver or retention options are invalid")}
end
