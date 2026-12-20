defmodule WotexLabWorkbench.SessionAvailabilityTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Lab.Error
  alias WotexLabWorkbench.Sessions

  setup do
    lab = start_supervised!({Wotex.Lab, id: "availability", max_children: 128})

    registry =
      start_supervised!(
        {Sessions,
         lab: lab, ttl_ms: 60_000, sweep_ms: 30_000, max_sessions: 8, name: __MODULE__.Registry}
      )

    {:ok, session} = Sessions.open(registry)
    {:sessions, rooms, :supervisor, _} = List.keyfind(Supervisor.which_children(lab), :sessions, 0)
    %{lab: lab, registry: registry, session: session, rooms: rooms}
  end

  test "an unavailable registry returns a bounded error without the request", %{session: session} do
    {pid, ref} = spawn_monitor(fn -> :ok end)
    assert_receive {:DOWN, ^ref, :process, ^pid, :normal}
    token = session.token

    for result <- [
          Sessions.open(pid),
          Sessions.verify(pid, token),
          Sessions.admit(pid, token, :run),
          Sessions.room_profiles(pid, token),
          Sessions.end_room(pid, token, nil),
          Sessions.put_theme(pid, token, "dark"),
          Sessions.put_dashboard(pid, token, []),
          Sessions.board(pid, token),
          Sessions.change_board(pid, token, nil, :reset),
          Sessions.put_presentation(pid, token, nil, %{}),
          Sessions.presentation(pid, token, :take),
          Sessions.revoke(pid, token)
        ] do
      assert_unavailable(result, token)
    end
  end

  test "registry diagnostics report only the session count", %{session: session, registry: registry} do
    status = inspect(:sys.get_status(registry), limit: :infinity, printable_limit: :infinity)
    refute status =~ session.token
    refute status =~ session.id
    assert status =~ "session_count"
  end

  test "late admissions cannot retain rooms or postpone revocation", %{
    session: session,
    registry: registry,
    rooms: rooms
  } do
    {:ok, other} = Sessions.open(registry)
    {:ok, revoked} = Sessions.open(registry)
    :ok = :sys.suspend(rooms)

    try do
      first = Task.async(fn -> Sessions.admit(registry, session.token, :run) end)
      await_start(rooms)

      calls = [
        {first, session.token},
        {Task.async(fn -> Sessions.admit(registry, other.token, :run) end), other.token},
        {Task.async(fn -> Sessions.put_theme(registry, other.token, "dark") end), other.token},
        {Task.async(fn -> Sessions.revoke(registry, revoked.token) end), revoked.token}
      ]

      for {task, token} <- calls, do: assert_unavailable(Task.await(task, 10_000), token)
    after
      :ok = :sys.resume(rooms)
    end

    assert {:ok, ^session} = Sessions.verify(registry, session.token)
    assert {:ok, ^other} = Sessions.verify(registry, other.token)
    assert {:error, %Error{code: :unknown_session}} = Sessions.verify(registry, revoked.token)
    assert DynamicSupervisor.count_children(rooms).active == 0
    assert {:ok, %{room: room}} = Sessions.admit(registry, session.token, :run)
    assert Process.alive?(room)
    assert :ok = Sessions.revoke(registry, session.token)
  end

  test "a caller lost during startup cannot claim the new room", %{
    session: session,
    registry: registry,
    rooms: rooms
  } do
    :ok = :sys.suspend(rooms)

    try do
      task =
        Task.async(fn -> Sessions.admit(registry, session.token, {:start_room, "loopback"}) end)

      await_start(rooms)
      assert nil == Task.shutdown(task, :brutal_kill)
    after
      :ok = :sys.resume(rooms)
    end

    assert {:ok, ^session} = Sessions.verify(registry, session.token)
    assert DynamicSupervisor.count_children(rooms).active == 0
  end

  test "starting a room cannot extend a session past its original expiry", %{
    lab: lab,
    rooms: rooms
  } do
    registry =
      start_supervised!(
        {Sessions,
         lab: lab, ttl_ms: 1_000, sweep_ms: 1_000, max_sessions: 1, name: __MODULE__.ShortLived},
        id: :short_lived
      )

    {:ok, session} = Sessions.open(registry)
    :ok = :sys.suspend(rooms)

    task =
      try do
        task = Task.async(fn -> Sessions.admit(registry, session.token, :run) end)
        await_start(rooms)
        Process.sleep(max(0, session.expires_at - System.monotonic_time(:millisecond)))
        task
      after
        :ok = :sys.resume(rooms)
      end

    assert {:error, %Error{code: :expired_session}} = Task.await(task)
    assert 0 == Sessions.count(registry)
    assert DynamicSupervisor.count_children(rooms).active == 0
  end

  defp await_start(rooms, attempts \\ 100)
  defp await_start(_, 0), do: flunk("room startup was never requested")

  defp await_start(rooms, attempts) do
    case Process.info(rooms, :message_queue_len) do
      {:message_queue_len, 0} ->
        Process.sleep(5)
        await_start(rooms, attempts - 1)

      {:message_queue_len, _} ->
        :ok
    end
  end

  defp assert_unavailable(result, token) do
    assert {:error, %Error{phase: :session, code: :session_unavailable} = error} = result
    refute inspect(error, limit: :infinity, printable_limit: :infinity) =~ token
  end
end
