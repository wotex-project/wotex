defmodule WotexLabWorkbench.Observability.OperatorListener do
  @moduledoc false

  # The metric scrape and metric query endpoints share this listener setup, so
  # they cannot drift apart in connection, header or timeout limits.

  alias WotexLabWorkbench.Observability.OperatorTransport

  @doc false
  @spec start_link(module(), keyword()) :: Supervisor.on_start()
  def start_link(plug, opts) do
    transport = Keyword.get(opts, :transport, :local)

    {socket, bandit} =
      transport
      |> OperatorTransport.bandit_options(
        backlog: 8,
        send_timeout: 2_000,
        send_timeout_close: true
      )
      |> Keyword.pop!(:transport_options)

    Bandit.start_link(
      bandit ++
        [
          plug: {plug, {Keyword.fetch!(opts, :token_digest), transport}},
          port: Keyword.fetch!(opts, :port),
          startup_log: false,
          thousand_island_options: [
            supervisor_options: [name: plug],
            num_acceptors: 1,
            num_connections: 8,
            max_connections_retry_count: 0,
            read_timeout: 2_000,
            shutdown_timeout: 2_000,
            transport_options: socket
          ],
          http_options: [
            compress: false,
            log_exceptions_with_status_codes: [],
            log_protocol_errors: false,
            log_client_closures: false
          ],
          http_1_options: [
            max_requests: 1,
            max_request_line_length: 1_024,
            max_header_length: 2_048,
            max_header_count: 16
          ],
          http_2_options: [enabled: false],
          websocket_options: [enabled: false]
        ]
    )
  end
end
