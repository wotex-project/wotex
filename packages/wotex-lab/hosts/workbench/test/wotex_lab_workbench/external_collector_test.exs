Code.require_file("../../../../test/support/remote_write_decoder.ex", __DIR__)
Code.require_file("../support/external_collector/receiver.exs", __DIR__)

defmodule WotexLabWorkbench.ExternalCollectorTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Lab.Metrics.{Exposition, RemoteWrite, Snappy}
  alias WotexLabWorkbench.{Room, Sessions}
  alias WotexLabWorkbench.Test.{Collector, CollectorReceiver, MixedPeers, ScriptedModbusPeer}
  alias WotexLabWorkbench.Test.CollectorObservations, as: Observations

  test "the local receiver accepts a standalone writer and refuses invalid requests atomically" do
    receiver = CollectorReceiver.start(%{writer: "test-writer"})
    metric = "wotex_lab_nx_batch_rows"
    text = ~s(# TYPE #{metric} gauge\n#{metric}{profile="thermal"} 0\n)
    assert {:ok, snapshot} = Exposition.parse(text, wall_time_ms: 42)
    labels = [{"instance", "workbench"}, {"job", "wotex-lab"}]
    assert {:ok, write} = RemoteWrite.encode(snapshot, labels: labels)
    url = receiver.write_url
    opts = [headers: write.headers, body: write.body, retry: false]
    assert Req.post!(url, opts).status == 401
    assert Req.post!(url, Keyword.put(opts, :auth, {:basic, "writer:wrong"})).status == 401
    opts = Keyword.put(opts, :auth, {:basic, "writer:test-writer"})
    assert Req.post!(url <> "/other", opts).status == 404
    assert Req.post!(url, Keyword.put(opts, :headers, [])).status == 400
    assert Req.post!(url, Keyword.put(opts, :body, <<1>>)).status == 400

    # Each WriteRequest contains a repeated series field. One invalid series
    # must invalidate the entire batch, including any earlier valid series.
    assert {:ok, wrong} = RemoteWrite.encode(snapshot, labels: [{"job", "elsewhere"}])
    assert {:ok, valid} = Snappy.decompress(write.body)
    assert {:ok, invalid} = Snappy.decompress(wrong.body)

    for raw <- [valid <> invalid, :binary.copy(valid, 501), <<10, 1>>] do
      assert {:ok, body} = Snappy.compress(raw)
      assert Req.post!(url, Keyword.put(opts, :body, body)).status == 400
    end

    assert receiver.samples.(metric) == []
    assert Req.post!(url, opts).status == 204
    assert [%{timestamp: 42, value: +0.0, labels: actual}] = receiver.samples.(metric)
    assert actual == Map.new([{"profile", "thermal"} | labels])
  end

  test "a rejected write leaves only the unread suffix on the connection" do
    auth = "Basic " <> Base.encode64("writer:test-writer")
    opts = CollectorReceiver.init({self(), :crypto.hash(:sha256, auth), []})
    assert {:ok, invalid} = Snappy.compress(<<10, 1>>)
    large = :binary.copy(<<0>>, 1_048_576) <> "tail"

    for {body, unread} <- [{<<1>>, ""}, {invalid, ""}, {large, "tail"}] do
      conn =
        Plug.Test.conn(:post, "/v1/prometheus/write", body)
        |> Plug.Conn.put_req_header("authorization", auth)
        |> Plug.Conn.put_req_header("content-encoding", "snappy")
        |> Plug.Conn.put_req_header("content-type", "application/x-protobuf")
        |> Plug.Conn.put_req_header("x-prometheus-remote-write-version", "0.1.0")
        |> CollectorReceiver.call(opts)

      assert conn.status == 400
      assert {:ok, rest, _} = Plug.Conn.read_body(conn)
      assert rest == unread
    end
  end

  @tag external_collector: true, timeout: 180_000
  test "a standalone agent delivers catalogue samples and recovers after denied scrapes" do
    credentials = Collector.credentials()
    receiver = CollectorReceiver.start(credentials)
    port = Collector.listener(credentials)
    {collector, url} = Collector.start(receiver, port)
    capture = Observations.capture(receiver, port, url)
    assert :ok = Observations.interrupt(receiver, capture, url)
    assert :ok = Collector.stop(collector)
  end

  @tag collector_room: true, timeout: 180_000
  test "owner loss at startup and a collector stop during a read leave the room isolated" do
    credentials = Collector.credentials()
    receiver = CollectorReceiver.start(credentials)
    port = Collector.listener(credentials)
    owner = spawn_link(fn -> Process.sleep(:infinity) end)
    {starting, url} = Collector.start(receiver, port, owner)
    ref = Process.monitor(starting)
    Process.unlink(owner)
    Process.exit(owner, :kill)
    assert_receive {:DOWN, ^ref, :process, ^starting, :normal}, 7_000
    assert {:error, :econnrefused} = :gen_tcp.connect({127, 0, 0, 1}, URI.parse(url).port, [], 500)

    {collector, url} = Collector.start(receiver, port)

    Observations.await(fn ->
      match?({:ok, %{status: 200}}, Req.get(url <> "/-/ready", retry: false))
    end)

    peers = MixedPeers.start(ScriptedModbusPeer.start(lose_ack: false))
    lab = start_supervised!({Wotex.Lab, id: "collector", max_children: 128})

    registry =
      start_supervised!(
        {Sessions,
         [lab: lab, ttl_ms: 60_000, sweep_ms: 50, max_sessions: 8, name: __MODULE__.Registry] ++
           peers.options}
      )

    {:ok, session} = Sessions.open(registry)
    {:ok, %{room: room}} = Sessions.admit(registry, session.token, {:start_room, "zone"})
    read_while_stopping(room, peers.http.controller, collector)
    assert {:ok, %{value: 420}} = Room.read_property(room, "meter", "power")
    refute_received {:scripted_modbus, <<1, 16, _::binary>>}
    assert {:ok, _} = Sessions.end_room(registry, session.token, room)
  end

  defp read_while_stopping(room, controller, collector) do
    :ok = :sys.suspend(controller)
    read = Task.async(fn -> Room.read_property(room, "thermostat", "temperature") end)

    try do
      Observations.await(
        fn -> Process.info(controller, :message_queue_len) != {:message_queue_len, 0} end,
        5
      )

      :ok = Collector.stop(collector)
    after
      :sys.resume(controller)
    end

    assert {:ok, %{value: 21.5}} = Task.await(read)
    assert_received {:http_get, "/temperature"}
  end
end
