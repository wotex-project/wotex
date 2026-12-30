Code.require_file("secure_camera_client.exs", __DIR__)

defmodule Wotex.Streams.Check.CameraConsumer do
  @moduledoc false

  alias Wotex.Streams.{SecureCamera, Session}
  alias Wotex.Streams.SecureCameraClient, as: Client

  @doc "Reads synthetic packets from the independent peer using installed code."
  @spec run() :: :ok
  def run do
    {:ok, _} = Application.ensure_all_started(:ssl)
    {:ok, supervisor} = Supervisor.start_link([], strategy: :one_for_one)
    requests = :atomics.new(1, [])

    route = %{
      "uri" => "rtsps://127.0.0.1:8322/synthetic",
      "track" => "trackID=0",
      "offer" => "tls-interleaved",
      "ca_der" => File.read!("ca.der"),
      "certificate_sha256" => File.read!("leaf.sha256"),
      "credentials" => fn ->
        :atomics.add(requests, 1, 1)
        {:ok, "watch", File.read!("password")}
      end
    }

    try do
      "source_lost" =
        refused(
          supervisor,
          %{route | "certificate_sha256" => String.duplicate("0", 64)}
        )

      0 = :atomics.get(requests, 1)

      denial =
        refused(
          supervisor,
          %{route | "credentials" => fn -> {:ok, "watch", "incorrect"} end}
        )

      true = denial in ["unauthorized", "unknown_handoff"]
      result = observe(supervisor, route)
      4 = :atomics.get(requests, 1)
      %{active: 0} = Supervisor.count_children(supervisor)
      pin = SecureCamera.registration()

      IO.puts(
        JSON.encode!(
          Map.merge(result, %{
            "implementation" => pin["implementation_ref"]["sha256"],
            "vectors" => pin["vector_ref"]["sha256"],
            "credential_calls" => 4,
            "negative_cases" => 2,
            "invalid_login" => denial,
            "sender_report" => true,
            "remaining_children" => 0
          })
        )
      )
    after
      Supervisor.stop(supervisor)
    end
  end

  defp with_session(supervisor, route, fun) do
    options = %{owner: self(), id: Client.descriptor()["id"]}
    {:ok, producer} = Supervisor.start_child(supervisor, SecureCamera.child_spec(options))
    config = Client.configuration(route, producer)
    {:ok, pid} = Supervisor.start_child(supervisor, Session.child_spec(config))
    refs = Enum.map([pid, producer], &Process.monitor/1)
    result = fun.({pid, config.initial_status["session_epoch"]})

    for ref <- refs do
      receive do
        {:DOWN, ^ref, :process, _, :normal} -> :ok
      after
        1500 -> raise "camera did not retire"
      end
    end

    result
  end

  defp refused(supervisor, route) do
    with_session(supervisor, route, fn camera ->
      {:error, %{"code" => code}} = Client.control(camera, 1, "open")
      code
    end)
  end

  defp observe(supervisor, route) do
    with_session(supervisor, route, fn {pid, _} = camera ->
      {:ok, _} = Client.control(camera, 1, "open")
      {:ok, _} = Client.control(camera, 2, "start")

      result =
        drain(pid, System.monotonic_time(:millisecond) + 8500, %{packets: 0, fragments: 0, bytes: 0})

      {:ok, %{"status" => %{"streams" => [%{"queued_bytes" => 0}]}}} =
        Client.control(camera, 3, "status")

      {:ok, _} = Client.control(camera, 4, "stop")
      {:ok, _} = Client.control(camera, 5, "close")
      result
    end)
  end

  defp drain(pid, deadline, counts) do
    if System.monotonic_time(:millisecond) > deadline, do: raise("missing packets or sender report")

    receive do
      {:wotex_frame, ^pid, token, %{"payload" => <<_::3, type::5, _::binary>> = payload}} ->
        :ok = Session.release(pid, token)

        drain(pid, deadline, %{
          packets: counts.packets + 1,
          fragments: counts.fragments + if(type == 28, do: 1, else: 0),
          bytes: counts.bytes + byte_size(payload)
        })

      {:wotex_stream_lost, ^pid, %{"code" => code}} ->
        raise("camera retired with #{code} after #{counts.packets} packets")
    after
      50 ->
        # Test-only observation. Never copy or emit internal state.
        if counts.packets >= 24 and counts.fragments > 0 and
             match?(%{packet_count: n} when n > 0, :sys.get_state(pid).handle.report) do
          counts
        else
          drain(pid, deadline, counts)
        end
    end
  end
end

Wotex.Streams.Check.CameraConsumer.run()
