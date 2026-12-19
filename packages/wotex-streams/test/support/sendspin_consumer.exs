Code.require_file("../support/sendspin_session.exs", __DIR__)

defmodule WotexStreamsArchiveConsumer.SendspinTest do
  @moduledoc false

  use ExUnit.Case

  alias Wotex.Streams.{Registration, Sendspin, Session}
  alias WotexStreamsArchiveConsumer.Player

  @inputs JSON.decode!(File.read!(Path.join(__DIR__, "inputs.json")))
  @capture File.read!(Path.join(__DIR__, "../support/sendspin_peer.json"))
  @peer JSON.decode!(@capture)
  @runs @peer["runs"]
  @pin Player.pin(@inputs)
  @deny {:error, %{"code" => "unauthorized", "path" => []}}

  defp configuration(n, run, override \\ %{}) do
    owner = self()
    now = List.last(run["chunks"])["callback_us"]
    seen = Player.observation(n, @peer["sdk"], @peer["current"])

    ports = %{
      observe: fn session, op ->
        send(owner, {:observe, session, op})
        {:ok, seen, now + 40_000_000}
      end,
      project: fn session, ref, ticks ->
        send(owner, {:project, session, ref, ticks})
        record = Enum.find(run["chunks"], &(&1["assigned_us"] == ticks))
        {:ok, ref, ticks, record["play_us"]}
      end,
      release: fn connection, ctx ->
        send(owner, {:detach, ctx.session, connection, ctx.local_only, ctx.deadline_us > now})
        :ok
      end
    }

    options = Player.options(@pin, n, fn -> now end, Map.merge(ports, override))
    {options, now}
  end

  defp closed(pid, n) do
    monitor = Process.monitor(pid)
    connection = Player.association(n)["connection_ref"]
    assert_receive {:detach, ^pid, ^connection, true, true}
    assert_receive {:DOWN, ^monitor, :process, ^pid, _}, 1000
    refute_received {:detach, ^pid, _, _, _}
  end

  defp active(n, {options, now}) do
    pid = start_supervised!(Session.child_spec(options))
    refute_received {:observe, ^pid, _}
    assert {:ok, _} = Player.command(pid, n, 1, "open", now)
    assert {:ok, result} = Player.command(pid, n, 2, "start", now)
    assert {:ok, ^result} = Player.command(pid, n, 2, "start", now)
    {pid, now}
  end

  defp digest(bytes), do: :crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)

  defp body(chunk, index) do
    payload = Player.payload(index)
    assert digest(payload) == chunk["payload_sha256"]
    bytes = Base.decode16!(chunk["header"], case: :lower) <> payload
    assert digest(bytes) == chunk["packet_sha256"]
    assert <<4, ticks::signed-64, ahead::32, ^payload::binary>> = bytes
    assert ticks == chunk["assigned_us"] and ahead == chunk["send_ahead_us"]
    bytes
  end

  test "the installed registration agrees with independent inputs and the approved selection" do
    assert @pin == Sendspin.registration()
    assert @inputs["peer"] == digest(@capture)

    assert @inputs["session"] ==
             digest(File.read!(Path.join(__DIR__, "../support/sendspin_session.exs")))

    assert @peer["sdk"]["version"] == @peer["current"]["helper"]
    assert Enum.map(@runs, & &1["mode"]) == ~w(close withdraw move)
    {o, _} = configuration(1, hd(@runs))
    assert :ok = Registration.check(@pin, Sendspin.registration(), o.descriptor, "start", o.limits)
    changed = put_in(@pin, ["timing_contract", "version"], "1.0.1")

    assert {:error, %{"code" => "stale_basis"}} =
             Sendspin.install(changed, o.descriptor, o.limits, nil, nil)

    refute_received {:observe, _, _}
  end

  test "all six independently timed bodies result in exactly six unchanged payloads" do
    for {run, n} <- Enum.with_index(@runs, 1) do
      {pid, now} = active(n, configuration(n, run))
      [first, second] = run["chunks"]
      assert first["assigned_us"] > run["transmitted_us"]
      assert second["assigned_us"] - first["assigned_us"] == 25_000
      assert [["stopped", 1], ["playing", 1] | _] = run["groups"]

      for {chunk, i} <- Enum.with_index(run["chunks"]) do
        packet = body(chunk, i)
        assert {:ok, result} = Player.offer(pid, n, packet, chunk["callback_us"])

        assert result == %{
                 "play_time_us" => to_string(chunk["play_us"]),
                 "timestamp_us" => to_string(chunk["assigned_us"]),
                 "send_ahead_us" => to_string(chunk["send_ahead_us"])
               }

        assert_received {:project, ^pid, ref, tick}
        assert ref == Player.association(n)["clock_ref"] and tick == chunk["assigned_us"]
        assert_receive {:wotex_frame, ^pid, token, frame}
        assert frame["payload"] == Player.payload(i)
        assert frame["sequence"] == to_string(i + 1)
        assert frame["source_ticks"] == to_string(tick)
        assert frame["received_at"]["monotonic_us"] == to_string(chunk["callback_us"])
        assert :ok = Session.release(pid, token)
      end

      assert {:ok, %{"status" => %{"streams" => [stream]}}} =
               Player.command(pid, n, 3, "status", now)

      assert stream["queued_bytes"] == 0 and stream["accepted_bytes"] == "9600"
      assert stream["delivery"] == "reported" and stream["continuity"] == "continuous"
      assert stream["remote_tail"] == %{"bound_us" => nil, "ownership" => "unknown"}
      assert {:ok, %{"disposition" => "closed"}} = Player.command(pid, n, 4, "close", now)
      closed(pid, n)
    end

    refute_received {:wotex_frame, _, _, _}
  end

  test "an end while still playing, withdrawal and a new solo group all fence the next handoff" do
    for {run, n} <- Enum.with_index(@runs, 1) do
      assert %{"starts" => 1, "ends" => 1, "frames" => 2, "clears" => 0} = run["events"]
      assert run["end_roles"] == [["player"]]
      after_end = Map.merge(@peer["current"], run["change"])
      assert after_end["online"] and after_end["paired"] and after_end["members"] == [true]

      case run["mode"] do
        "close" -> assert after_end["report"] == "playing" and after_end["ends"] == 1
        "withdraw" -> refute after_end["available"]
        "move" -> assert after_end["group_count"] == 2 and not after_end["same_group"]
      end

      observe = fn _, op ->
        view = if op == "receive", do: after_end, else: @peer["current"]
        {:ok, Player.observation(n, @peer["sdk"], view), 9_223_372_036_854_775_807}
      end

      {pid, now} = active(n, configuration(n, run, %{observe: observe}))
      assert @deny = Player.offer(pid, n, body(List.last(run["chunks"]), 1), now)
      closed(pid, n)
    end

    refute_received {:project, _, _, _}
    refute_received {:wotex_frame, _, _, _}
  end

  test "wrong helper, role, pairing, clock, group expansion and source takeover fail closed" do
    run = hd(@runs)
    observed = Player.observation(1, @peer["sdk"], @peer["current"])

    for {key, field, value} <- [
          {"connection", "helper", "other"},
          {"connection", "active_roles", ["player@v2"]},
          {"connection", "pairing", "unpaired"},
          {"player", "clock", "acquiring"},
          {"group", "members",
           [Player.association(2)["player_ref"] | observed["group"]["members"]]},
          {"group", "takeover", "external"},
          {"association", "source_ref", Player.association(2)["source_ref"]},
          {"stream", "starts", 2},
          {"stream", "codec", "flac"}
        ] do
      changed = put_in(observed, [key, field], value)
      observe = fn _, _ -> {:ok, changed, 9_223_372_036_854_775_807} end
      {o, now} = configuration(1, run, %{observe: observe})
      pid = start_supervised!(Session.child_spec(o))
      assert @deny = Player.command(pid, 1, 1, "open", now)
    end

    refute_received {:detach, _, _, _, _}
    refute_received {:wotex_frame, _, _, _}
  end

  test "repetition and a full queue do not spend a second projection" do
    run = hd(@runs)
    {pid, now} = active(1, configuration(1, run))
    [first, second] = run["chunks"]
    packet = body(first, 0)
    assert {:ok, _} = Player.offer(pid, 1, packet, first["callback_us"])
    assert_received {:project, ^pid, _, _}
    assert_receive {:wotex_frame, ^pid, token, _}
    assert {:error, %{"code" => "original_retired"}} = Player.offer(pid, 1, packet, now)
    assert {:error, %{"code" => "capacity"}} = Player.offer(pid, 1, body(second, 1), now)
    assert {:error, %{"code" => "stale_basis"}} = Player.offer(pid, 2, body(second, 1), now)
    assert {:ok, %{"status" => %{"streams" => [stream]}}} = Player.command(pid, 1, 3, "status", now)
    assert stream["queued_bytes"] == 4800 and stream["duplicate_frames"] == "1"
    assert :ok = Session.release(pid, token)
    refute_received {:project, _, _, _}
    refute_received {:wotex_frame, _, _, _}
    assert {:ok, _} = Player.command(pid, 1, 4, "close", now)
    closed(pid, 1)
  end

  test "a projection for the previous filter retires the attachment without delivery" do
    run = hd(@runs)
    chunk = hd(run["chunks"])

    project = fn _, _, ticks ->
      {:ok, Player.association(1)["clock_ref"], ticks, chunk["play_us"]}
    end

    {pid, now} = active(2, configuration(2, run, %{project: project}))
    assert {:error, %{"code" => "clock_lost"}} = Player.offer(pid, 2, body(chunk, 0), now)
    closed(pid, 2)
    refute_received {:wotex_frame, _, _, _}
  end
end
