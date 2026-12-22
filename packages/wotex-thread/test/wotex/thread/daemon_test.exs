defmodule Wotex.Thread.DaemonTest do
  @moduledoc false

  use ExUnit.Case, async: true
  alias Wotex.Thread.{Address, Daemon}

  test "read-only Unix transport assembles fragments and owns cleanup" do
    {path, task} =
      peer(fn socket ->
        assert {:ok, "state\n"} = :gen_tcp.recv(socket, 0, 1000)
        :ok = :gen_tcp.send(socket, "leader\nDo")
        :ok = :gen_tcp.send(socket, "ne\n")
        assert {:error, :closed} = :gen_tcp.recv(socket, 0, 1000)
      end)

    assert {:ok, handle} = Daemon.connect(socket_path: path)
    assert {:ok, "leader"} = Daemon.request(handle, %{type: :state}, 1000)
    assert {:error, _} = Daemon.request(handle, %{type: :dataset_set}, 1000)
    assert {:error, _} = Daemon.request(handle, %{}, 1000)
    assert {:error, _} = Daemon.request(handle, %{type: :state}, 0)
    assert {:error, _} = Daemon.request(%{handle | owner: task.pid}, %{type: :state}, 1000)

    assert {:error, %{code: :wrong_owner}} =
             Task.await(Task.async(fn -> Daemon.disconnect(handle) end))

    assert :ok = Daemon.disconnect(handle)
    assert :ok = Daemon.disconnect(handle)
    assert {:error, _} = Daemon.disconnect(nil)
    Task.await(task)
  end

  test "the README example reads the state" do
    {path, task} =
      peer(fn socket ->
        assert {:ok, "state\n"} = :gen_tcp.recv(socket, 0, 1000)
        :ok = :gen_tcp.send(socket, "leader\nDone\n")
        assert {:error, :closed} = :gen_tcp.recv(socket, 0, 1000)
      end)

    readme = File.read!(Path.expand("../../../README.md", __DIR__))

    [example] =
      ~r/```elixir\n(.*?)```/s
      |> Regex.scan(readme, capture: :all_but_first)
      |> List.flatten()
      |> Enum.filter(&(&1 =~ "Wotex.Thread.Daemon"))

    {_, binding} =
      example
      |> String.replace("/run/openthread-wpan0.sock", path)
      |> Code.eval_string()

    assert binding[:role] == "leader"
    Task.await(task)
  end

  test "a short deadline closes the socket even if the send budget expires" do
    {path, task} =
      peer(fn socket ->
        # The deadline starts before socket validation. A timeout may precede the send.
        case :gen_tcp.recv(socket, 0, 1000) do
          {:error, :closed} -> :ok
          {:ok, "version\n"} -> assert {:error, :closed} = :gen_tcp.recv(socket, 0, 1000)
        end
      end)

    assert {:ok, handle} = Daemon.connect(socket_path: path)
    assert_timeout(handle, 10)
    Task.await(task)
  end

  test "a silent peer receives exactly one command before the read times out" do
    owner = self()

    {path, task} =
      peer(fn socket ->
        send(owner, {:accepted, self()})
        assert {:ok, "version\n"} = :gen_tcp.recv(socket, byte_size("version\n"), 1000)
        assert {:error, :closed} = :gen_tcp.recv(socket, 0, 1000)
      end)

    assert {:ok, handle} = Daemon.connect(socket_path: path)
    peer = task.pid
    assert_receive {:accepted, ^peer}, 1000
    assert_timeout(handle, 100)
    Task.await(task)
  end

  test "malformed configuration never creates a session" do
    path = socket_path()

    for opts <- [
          [],
          [:invalid],
          [socket_path: <<0>>],
          [socket_path: path, timeout: 0],
          [socket_path: path, timeout: 1000, unknown: true],
          [socket_path: path, socket_path: path],
          [socket_path: path <> "missing"]
        ],
        do: assert(match?({:error, _}, Daemon.connect(opts)))

    assert {:error, _} = Daemon.connect(nil)

    assert {:error, _} = Address.validate_message(%{type: :dataset_set})
  end

  test "a line beyond the packet size fails in the socket driver as response_limit" do
    {path, task} =
      peer(fn socket ->
        assert {:ok, "state\n"} = :gen_tcp.recv(socket, 0, 1000)
        :ok = :gen_tcp.send(socket, :binary.copy("x", 8193) <> "\n")
        assert {:error, :closed} = :gen_tcp.recv(socket, 0, 1000)
      end)

    assert {:ok, handle} = Daemon.connect(socket_path: path)

    # The driver refuses the line with :emsgsize only while its buffer exceeds packet_size.
    assert {:ok, [buffer: buffer, packet_size: 8192]} =
             :inet.getopts(handle.socket, [:buffer, :packet_size])

    assert buffer > 8192
    assert {:error, %{code: :response_limit}} = Daemon.request(handle, %{type: :state}, 1000)
    assert {:error, %{code: :transport_closed}} = Daemon.request(handle, %{type: :state}, 1000)
    Task.await(task)
  end

  test "remote errors and premature closure are distinct failures" do
    {error_path, error_task} =
      peer(fn socket ->
        assert {:ok, _} = :gen_tcp.recv(socket, 0, 1000)
        :ok = :gen_tcp.send(socket, "Error 1: failed\n")
        assert {:error, :closed} = :gen_tcp.recv(socket, 0, 1000)
      end)

    assert {:ok, error_handle} = Daemon.connect(socket_path: error_path)
    assert {:error, %{code: :remote_error}} = Daemon.request(error_handle, %{type: :state}, 1000)
    Task.await(error_task)

    {closed_path, closed_task} =
      peer(fn socket ->
        assert {:ok, _} = :gen_tcp.recv(socket, 0, 1000)
      end)

    assert {:ok, closed_handle} = Daemon.connect(socket_path: closed_path)

    assert {:error, %{code: :transport_closed}} =
             Daemon.request(closed_handle, %{type: :state}, 1000)

    Task.await(closed_task)
  end

  test "the socket closes when its owner exits" do
    {path, task} = peer(fn socket -> assert {:error, :closed} = :gen_tcp.recv(socket, 0, 1000) end)
    parent = self()

    owner =
      spawn(fn ->
        send(parent, {:owner_connected, Daemon.connect(socket_path: path)})
      end)

    monitor = Process.monitor(owner)
    assert_receive {:owner_connected, {:ok, _handle}}, 1000
    assert_receive {:DOWN, ^monitor, :process, ^owner, :normal}, 1000
    Task.await(task)
  end

  defp assert_timeout(handle, timeout) do
    deadline = System.monotonic_time(:millisecond) + timeout
    assert {:error, %{code: :timeout}} = Daemon.request(handle, %{type: :version}, timeout)
    assert System.monotonic_time(:millisecond) >= deadline
    assert Port.info(handle.socket) == nil
    assert {:error, %{code: :transport_closed}} = Daemon.request(handle, %{type: :version}, 1000)
  end

  defp socket_path do
    Path.join(System.tmp_dir!(), "wt-#{System.pid()}-#{System.unique_integer([:positive])}.sock")
  end

  defp peer(fun) do
    path = socket_path()
    parent = self()

    task =
      Task.async(fn ->
        {:ok, listener} = :gen_tcp.listen(0, [:binary, active: false, ifaddr: {:local, path}])
        send(parent, :listening)

        try do
          {:ok, socket} = :gen_tcp.accept(listener, 1000)

          try do
            fun.(socket)
          after
            :gen_tcp.close(socket)
          end
        after
          :gen_tcp.close(listener)
          File.rm(path)
        end
      end)

    assert_receive :listening, 1000
    {path, task}
  end
end
