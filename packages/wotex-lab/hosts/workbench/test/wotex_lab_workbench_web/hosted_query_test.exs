defmodule WotexLabWorkbenchWeb.HostedQueryTest do
  @moduledoc false

  use WotexLabWorkbenchWeb.ConnCase, async: false

  alias WotexLabWorkbench.{FakeGreptime, ScriptedServer}
  alias WotexLabWorkbench.Investigation.HostedBroker
  alias WotexLabWorkbench.Observability.DurableReader

  @path "/api/internal/hosted-investigation/v1/query"
  @capability "capability-of-the-running-question"

  setup do
    {_, port} = FakeGreptime.start(self())
    {:ok, config} = DurableReader.configure("http://127.0.0.1:#{port}", nil)
    binding = %{instance: "metrics-a", durable: DurableReader.executor(config)}

    start_supervised!(
      {ScriptedServer,
       name: HostedBroker,
       reply: fn
         {:authorize, :query, @capability} -> {:ok, binding}
         {:authorize, :query, _} -> {:error, :bridge_denied}
       end}
    )

    :ok
  end

  test "the model sees a missing value as null, and only its own tenant", %{conn: conn} do
    task = Task.async(fn -> ask(conn, query()) end)
    assert_receive {:fake_greptime, handler, exchange}, 2_000
    assert URI.decode_query(exchange.body)["query"] =~ ~s(instance="metrics-a")
    send(handler, {:reply, 200, empty_matrix()})

    answer = json_response(Task.await(task), 200)
    assert answer["points"] == []
    assert answer["freshness"] == nil
  end

  test "a wrong query says why", %{conn: conn} do
    wrong = Map.put(query(), "aggregation", "rate")
    assert json_response(ask(conn, wrong), 422) == %{"code" => "unsupported_query"}
    refute_received {:fake_greptime, _, _}
  end

  test "a question that has ended and another computer have no access", %{conn: conn} do
    assert json_response(ask(conn, query(), "ended"), 403)

    remote = %{conn | remote_ip: {203, 0, 113, 7}}
    assert json_response(ask(remote, query()), 403)
    refute_received {:fake_greptime, _, _}
  end

  defp ask(conn, request, capability \\ @capability) do
    conn
    |> put_req_header("authorization", "Bearer " <> capability)
    |> put_req_header("content-type", "application/json")
    |> post(@path, Jason.encode!(request))
  end

  defp query do
    %{
      "schema_version" => "1.0.0",
      "metric" => "nx_batch_rows",
      "aggregation" => "last",
      "start_at" => "2026-01-01T00:00:00Z",
      "end_at" => "2026-01-01T00:00:10Z",
      "step_ms" => 5_000
    }
  end

  defp empty_matrix,
    do: ~s({"status":"success","data":{"resultType":"matrix","result":[]}})
end
