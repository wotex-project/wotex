defmodule Wotex.Lab.SSESessionTest do
  @moduledoc false

  # Keep the short handshakes separate from concurrent HTTP pool and listener tests.
  use ExUnit.Case, async: false

  alias Wotex.Binding.HTTP.{Request, Response}
  alias Wotex.Lab.Adapters.HTTP.ReqClient
  alias Wotex.Lab.Adapters.HTTP.SSE.Session

  @parser [max_line_bytes: 1_024, max_event_bytes: 1_024]
  @head "HTTP/1.1 200 OK\r\ncontent-type: text/event-stream\r\ntransfer-encoding: chunked\r\n"

  test "closing a session that has already ended does not wait" do
    {url, server} = serve(@head <> "\r\n")
    assert {:ok, session, 200, _} = Session.open([url: url, retry: false], self(), @parser, 2_000)
    Process.unlink(session)
    monitor = Process.monitor(session)
    send(server, :close)
    assert_receive {:DOWN, ^monitor, :process, ^session, {:shutdown, _}}, 2_000

    {microseconds, :ok} = :timer.tc(fn -> Session.close(session) end)
    assert microseconds < 500_000
    assert Process.info(self(), :messages) == {:messages, []}
  end

  test "closing an open session ends it and its connection" do
    {url, server} = serve(@head <> "\r\n")
    assert {:ok, session, 200, _} = Session.open([url: url, retry: false], self(), @parser, 2_000)
    monitor = Process.monitor(session)
    assert Session.close(session) == :ok
    assert_receive {:DOWN, ^monitor, :process, ^session, reason}, 2_000
    assert reason in [:normal, :noproc]
    refute Process.alive?(session)
    send(server, {:report_close, self()})
    assert_receive :connection_closed, 2_000
  end

  test "an owner that has already stopped is refused before connecting" do
    owner = start_owner()
    stop_owner(owner)
    {:ok, listener} = :gen_tcp.listen(0, [:binary, active: false, ip: {127, 0, 0, 1}])
    {:ok, port} = :inet.port(listener)

    assert {:error, :owner_down} =
             ReqClient.subscribe(stream("http://127.0.0.1:#{port}/events"), nil, owner, %{
               handshake_timeout: 500
             })

    assert :gen_tcp.accept(listener, 0) == {:error, :timeout}
    :ok = :gen_tcp.close(listener)
  end

  test "the owner can stop during a pending handshake while the caller remains alive" do
    owner = start_owner()
    {url, server} = serve(nil)

    caller =
      Task.async(fn ->
        result = ReqClient.subscribe(stream(url), nil, owner, %{handshake_timeout: 10_000})
        {result, Process.info(self(), [:messages, :monitors])}
      end)

    send(server, {:report_request, self()})
    assert_receive :request_received, 2_000
    stop_owner(owner)
    assert {{:error, :owner_down}, [messages: [], monitors: []]} = Task.await(caller, 2_000)
    send(server, {:report_close, self()})
    assert_receive :connection_closed, 2_000
  end

  test "a normal owner exit closes an idle stream independently of the caller" do
    owner = start_owner()
    {url, server} = serve(@head <> "\r\n")
    assert {:ok, session, _} = ReqClient.subscribe(stream(url), nil, owner, %{})
    monitor = Process.monitor(session)
    stop_owner(owner)
    assert_receive {:DOWN, ^monitor, :process, ^session, :normal}, 2_000
    send(server, {:report_close, self()})
    assert_receive :connection_closed, 2_000
    assert :ok = ReqClient.close(session, %{})
    assert Process.info(self(), :messages) == {:messages, []}
  end

  test "an oversize line after a valid field closes the stream without waiting for more data" do
    {url, server} = serve(@head <> "\r\n")
    assert {:ok, session, 200, _} = Session.open([url: url, retry: false], self(), @parser, 2_000)
    Process.unlink(session)
    monitor = Process.monitor(session)
    send(server, {:chunk, ": ok\n" <> String.duplicate("x", 1_025)})

    assert_receive {:DOWN, ^monitor, :process, ^session, {:shutdown, :sse_line_too_long}}, 2_000
    refute_received {:wotex_transport_frame, _}
    send(server, {:report_close, self()})
    assert_receive :connection_closed, 2_000
  end

  test "a server that does not answer leaves no session and no message" do
    {url, server} = serve(nil)

    assert Session.open([url: url, retry: false], self(), @parser, 50) == {:error, :timeout}
    send(server, {:report_close, self()})
    assert_receive :connection_closed, 2_000
    assert Process.info(self(), :messages) == {:messages, []}
    assert Process.info(self(), :links) == {:links, []}
  end

  test "a session that crashes before the answer is an error for a caller that traps exits" do
    Process.flag(:trap_exit, true)

    ExUnit.CaptureLog.capture_log(fn ->
      assert Session.open([unknown_option: 1], self(), @parser, 2_000) ==
               {:error, :connect_failed}
    end)
  end

  test "a stream may set cookies and repeat fields" do
    {url, _} = serve(@head <> "set-cookie: a=1\r\nvary: accept\r\nvary: origin\r\n\r\n")

    assert {:ok, session, response} = ReqClient.subscribe(stream(url), nil, self(), %{})
    fields = Response.headers(response)
    assert {"vary", "accept, origin"} in fields
    refute List.keymember?(fields, "set-cookie", 0)
    assert ReqClient.close(session, %{}) == :ok
  end

  test "a stream whose headers are refused is closed" do
    {url, server} = serve(@head <> "x-wrong: \xFF\r\n\r\n")

    assert {:error, %{code: :invalid_header_value}} =
             ReqClient.subscribe(stream(url), nil, self(), %{})

    send(server, {:report_close, self()})
    assert_receive :connection_closed, 2_000
  end

  defp start_owner do
    spawn_link(fn ->
      receive do
        :finish -> :ok
      end
    end)
  end

  defp stop_owner(owner) do
    monitor = Process.monitor(owner)
    send(owner, :finish)
    assert_receive {:DOWN, ^monitor, :process, ^owner, :normal}, 2_000
  end

  defp stream(url) do
    {:ok, request} =
      Request.new("GET", url, [{"accept", "text/event-stream"}], nil,
        request_id: "stream",
        operation: :observeproperty,
        stream?: true,
        max_response_bytes: 1_024,
        max_event_bytes: 64
      )

    request
  end

  # Accepts one connection, sends `answer` and then keeps the connection open.
  defp serve(answer) do
    {:ok, listener} = :gen_tcp.listen(0, [:binary, active: false, ip: {127, 0, 0, 1}])
    {:ok, port} = :inet.port(listener)

    {:ok, server} =
      Task.start(fn ->
        receive do
          :ready -> await_command(accept(listener, answer))
        end
      end)

    on_exit(fn ->
      ref = Process.monitor(server)
      send(server, :close)
      assert_receive {:DOWN, ^ref, :process, ^server, _}, 3_000
    end)

    :ok = :gen_tcp.controlling_process(listener, server)
    send(server, :ready)
    {"http://127.0.0.1:#{port}/events", server}
  end

  # A client with a short deadline can give up before it connects or sends its
  # request. Then no connection is left open either.
  defp accept(listener, answer) do
    timeout = if is_nil(answer), do: 1_000, else: 2_500

    case :gen_tcp.accept(listener, timeout) do
      {:ok, socket} -> answer(socket, answer)
      {:error, :timeout} when answer == nil -> nil
    end
  end

  defp answer(socket, answer) do
    case :gen_tcp.recv(socket, 0, 1_000) do
      {:ok, _} ->
        if answer, do: :ok = :gen_tcp.send(socket, answer)
        socket

      {:error, :closed} when answer == nil ->
        nil
    end
  end

  defp await_command(socket) do
    receive do
      {:report_request, test} ->
        send(test, if(socket, do: :request_received, else: :no_request))
        await_command(socket)

      {:chunk, bytes} ->
        :ok =
          :gen_tcp.send(socket, [Integer.to_string(byte_size(bytes), 16), "\r\n", bytes, "\r\n"])

        await_command(socket)

      :close ->
        if socket, do: :gen_tcp.close(socket)

      {:report_close, test} ->
        if socket, do: {:error, :closed} = :gen_tcp.recv(socket, 0, 1_500)
        send(test, :connection_closed)
    end
  end
end
