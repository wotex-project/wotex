defmodule WotexLabWorkbench.Test.CollectorReceiver do
  @moduledoc false

  @behaviour Plug

  import ExUnit.Callbacks, only: [start_supervised!: 1]
  import Plug.Conn

  alias Wotex.Lab.Metrics.Snappy
  alias Wotex.Lab.Test.RemoteWriteDecoder
  alias WotexLabWorkbench.Test.Collector

  @max_bytes 1_048_576
  @max_samples 16_384

  @doc "Collects remote write samples in a bounded test process on IPv4 loopback."
  @spec start(map()) :: map()
  def start(credentials) do
    owner = start_supervised!({Agent, fn -> [] end})
    auth = "Basic " <> Base.encode64("writer:" <> credentials.writer)
    opts = {owner, :crypto.hash(:sha256, auth), Collector.expected()["names"]}

    server =
      start_supervised!(
        {Bandit, plug: {__MODULE__, opts}, ip: {127, 0, 0, 1}, port: 0, startup_log: false}
      )

    {:ok, {{127, 0, 0, 1}, port}} = ThousandIsland.listener_info(server)

    ExUnit.Callbacks.on_exit(fn ->
      {:error, :econnrefused} = :gen_tcp.connect({127, 0, 0, 1}, port, [], 500)
    end)

    %{
      credentials: credentials,
      write_url: "http://127.0.0.1:#{port}/v1/prometheus/write",
      samples: &samples(owner, &1)
    }
  end

  defp samples(owner, name),
    do: Agent.get(owner, fn rows -> Enum.filter(rows, &(&1.name == name)) end)

  @impl Plug
  def init(opts), do: opts

  @impl Plug
  def call(
        %{method: "POST", request_path: "/v1/prometheus/write", query_string: ""} = conn,
        {owner, digest, names}
      ) do
    with [auth] <- get_req_header(conn, "authorization"),
         ^digest <- :crypto.hash(:sha256, auth) do
      receive_batch(conn, owner, names)
    else
      _ -> send_resp(conn, 401, "")
    end
  end

  def call(conn, _), do: send_resp(conn, 404, "")

  defp receive_batch(conn, owner, names) do
    with ["snappy"] <- get_req_header(conn, "content-encoding"),
         ["application/x-protobuf"] <- get_req_header(conn, "content-type"),
         ["0.1.0"] <- get_req_header(conn, "x-prometheus-remote-write-version"),
         {:ok, body, conn} <- read_body(conn, length: @max_bytes, read_timeout: 2_000) do
      store_batch(conn, owner, names, body)
    else
      {:more, _, partial} -> send_resp(partial, 400, "")
      _ -> send_resp(conn, 400, "")
    end
  end

  # Even a rejected batch must return the connection from read_body/2.
  # Otherwise the adapter can try to drain the same bytes again on keep-alive.
  defp store_batch(conn, owner, names, body) do
    with {:ok, raw} <- Snappy.decompress(body, max_bytes: @max_bytes),
         {:ok, batch} <- decode(raw, names) do
      status =
        Agent.get_and_update(owner, fn rows ->
          if length(rows) + length(batch) <= @max_samples,
            do: {204, batch ++ rows},
            else: {413, rows}
        end)

      send_resp(conn, status, "")
    else
      _ -> send_resp(conn, 400, "")
    end
  end

  defp decode(raw, names) do
    rows =
      for series <- RemoteWriteDecoder.decode_request(raw),
          {timestamp, value} <- series.samples do
        fields = Map.new(series.labels)
        true = map_size(fields) == length(series.labels)
        {name, labels} = Map.pop!(fields, "__name__")
        true = name in names and is_integer(timestamp) and timestamp > 0
        %{"job" => "wotex-lab", "instance" => "workbench"} = labels
        %{name: name, labels: labels, timestamp: timestamp, value: value}
      end

    if length(rows) in 1..500, do: {:ok, rows}, else: :error
  rescue
    [ArgumentError, CaseClauseError, FunctionClauseError, KeyError, MatchError] -> :error
  end
end
