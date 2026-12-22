defmodule Wotex.Lab.Otlp.GreptimeSink do
  @moduledoc """
  Sends traces and logs to GreptimeDB.

  `new/1` makes the sink for `Wotex.Lab.Otlp.Exporter`.

  | Option | Meaning |
  | --- | --- |
  | `url` | Ends in `/v1/otlp` |
  | `database` | Optional. Its time to keep data then also applies here |
  | `credential` | A function that returns `{:ok, credential}` or `:error`. It is called for each message |
  | `profile`, `audience`, `tls_ca_certfile`, `receive_timeout`, `connect_timeout` | As for `Wotex.Lab.Metrics.ReqSink` |

  If your function gives no credential, nothing is sent and the error is `credential_unavailable`. Without the option, messages
  have no password.

  Traces need the header `x-greptime-pipeline-name: greptime_trace_v1` in GreptimeDB 1.1.4, which is added. Logs go to the
  default table.
  """

  alias Wotex.Lab.Error
  alias Wotex.Lab.Metrics.{ReqSink, Retention}

  @transport_keys [:profile, :audience, :tls_ca_certfile, :receive_timeout, :connect_timeout]
  @paths %{traces: "/v1/traces", logs: "/v1/logs"}

  @typedoc "A sink for `Wotex.Lab.Otlp.Exporter`."
  @type sink :: (:traces | :logs, %{body: binary(), headers: [{String.t(), String.t()}]} ->
                   {:ok, %{status: pos_integer(), body: binary()}} | {:error, Error.t()})

  @doc "Admits a GreptimeDB OTLP base URL, optional database and transport keys."
  @spec new(map()) :: {:ok, sink()} | {:error, Error.t()}
  def new(%{url: url} = config) when is_binary(url) do
    database = Map.get(config, :database)
    credential = Map.get(config, :credential)
    extra = Map.keys(config) -- [:url, :database, :credential | @transport_keys]

    with true <- extra == [],
         true <- is_nil(credential) or is_function(credential, 0),
         true <- byte_size(url) in 1..2_048 and String.ends_with?(url, "/v1/otlp"),
         %URI{query: nil, fragment: nil, userinfo: nil} <- URI.parse(url),
         :ok <- database_ok(database) do
      transport =
        config
        |> Map.take(@transport_keys)
        |> Map.put(:max_response_bytes, 4_096)

      {:ok,
       fn signal, request -> write({url, database, credential}, transport, signal, request) end}
    else
      _ -> invalid()
    end
  end

  def new(_), do: invalid()

  defp write({url, database, credential}, transport, signal, %{headers: headers} = request)
       when is_map_key(@paths, signal) do
    added =
      if(signal == :traces, do: [{"x-greptime-pipeline-name", "greptime_trace_v1"}], else: []) ++
        if database, do: [{"x-greptime-db-name", database}], else: []

    with {:ok, credential} <- resolve(credential) do
      exchange(
        %{request | headers: added ++ headers},
        credential,
        Map.put(transport, :url, url <> Map.fetch!(@paths, signal))
      )
    end
  end

  # Without the optional Req client `ReqSink.write/3` admits the request and
  # answers `:client_unavailable`, which the sink passes on unchanged.
  if Code.ensure_loaded?(Req) do
    defp exchange(request, credential, transport) do
      with {:ok, %{status: status, body: body}} <- ReqSink.write(request, credential, transport),
           do: {:ok, %{status: status, body: body}}
    end
  else
    defp exchange(request, credential, transport),
      do: ReqSink.write(request, credential, transport)
  end

  defp resolve(nil), do: {:ok, nil}

  defp resolve(lookup) do
    case lookup.() do
      {:ok, nil} -> credential_unavailable()
      {:ok, credential} -> {:ok, credential}
      _ -> credential_unavailable()
    end
  end

  defp credential_unavailable do
    {:error,
     Error.new(:credential_unavailable, :export, "OTLP credential is unavailable",
       class: :unavailable
     )}
  end

  defp database_ok(nil), do: :ok

  defp database_ok(database) do
    case Retention.database(database) do
      {:ok, _} -> :ok
      error -> error
    end
  end

  defp invalid,
    do: {:error, Error.new(:invalid_otlp_sink, :construction, "OTLP sink configuration is invalid")}
end
