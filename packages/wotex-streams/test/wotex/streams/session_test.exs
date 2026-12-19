Code.require_file("../../support/peer.exs", __DIR__)

defmodule Wotex.Streams.SessionTest do
  @moduledoc false

  use ExUnit.Case, async: true
  alias Wotex.Streams.{Peer, Session}

  @v JSON.decode!(File.read!("priv/vectors/session.json"))
  @frame Map.put(@v["frame"], "payload", Base.decode16!(@v["payload_hex"]))
  @clock @frame["received_at"]["clock_epoch"]
  @next String.duplicate("7", 32)

  defp options(handler \\ fn _, value -> value end) do
    %{
      owner: self(),
      receiver: self(),
      producer: self(),
      restart: :temporary,
      descriptor: @v["descriptor"],
      limits: @v["limits"],
      initial_status: @v["status"],
      binding: {Peer, {self(), handler}},
      basis: "installed",
      lease_ms: 1000,
      clock: fn -> {@clock, 0} end,
      clock_epoch: @clock,
      guard: fn _ -> {:ok, "installed", 2_000_000} end,
      next_epochs: fn _ -> [@next] end,
      profile: %{
        descriptor: @v["descriptor"],
        operations: ~w(close open pause resume start status stop),
        flags: ~w(discontinuity)
      }
    }
  end

  defp request(seq, op) do
    payload = if op == "renew", do: %{"lease_ms" => 2000}, else: %{}

    Map.merge(@v["control"], %{
      "operation" => op,
      "request_sequence" => to_string(seq),
      "request_id" => "request-#{seq}",
      "payload" => payload
    })
  end

  defp session(opts \\ options()) do
    start_supervised!(Session.child_spec(opts))
  end

  defp active(opts \\ options()) do
    pid = session(opts)
    assert {:ok, %{"status" => %{"state" => "ready"}}} = Session.control(pid, request(1, "open"))
    assert {:ok, %{"status" => %{"state" => "active"}}} = Session.control(pid, request(2, "start"))
    pid
  end

  test "a later first sequence cannot resolve custody or consume sequence one" do
    pid = session()
    assert {:error, %{"code" => "invalid_input"}} = Session.control(pid, request(2, "open"))
    refute_received {:port, _, _, _}
    assert {:ok, _} = Session.control(pid, request(1, "open"))
    assert_receive {:port, :prepare, _, _}
    assert_receive {:port, :open, _, _}
    assert {:ok, _} = Session.control(pid, request(3, "start"))
    assert {:error, %{"code" => "original_retired"}} = Session.control(pid, request(2, "open"))
    assert_receive {:port, "start", _, _}
    refute_received {:port, _, _, _}
  end

  test "vector originals, high watermark, renewal without dispatch and exact close" do
    pid = session()
    refute_received {:port, _, _, _}

    for [seq, op, outcome] <- @v["trace"] do
      case Session.control(pid, request(seq, op)) do
        {:ok, result} -> assert result["status"]["state"] == outcome
        {:error, error} -> assert error["code"] == outcome
      end
    end

    for op <- [:prepare, :open, "start", "pause", :close] do
      assert_received {:port, ^op, _, _}
    end

    refute_received {:port, _, _, _}
    assert {:error, %{"code" => "stale_epoch"}} = Session.control(pid, request(6, "start"))
  end

  test "early frames, unsupported operations, changed originals, stale epochs and wrong caller refuse" do
    pid = session()
    assert {:error, %{"code" => "unsupported_operation"}} = Session.ingest(pid, @frame)
    assert {:error, _} = Session.control(pid, %{})
    assert {:error, _} = Session.control(nil, request(1, "open"))
    assert {:error, _} = Session.control(self(), request(1, "open"))
    assert {:error, _} = Session.release(pid, "invalid")

    assert {:error, %{"code" => "stale_epoch"}} =
             Session.control(pid, Map.put(request(1, "open"), "expected_session_epoch", @next))

    assert {:error, %{"code" => "deadline"}} =
             Session.control(pid, Map.put(request(1, "open"), "deadline_us", "0"))

    assert {:error, %{"code" => "request_conflict"}} =
             Session.control(pid, Map.put(request(2, "open"), "request_id", "request-1"))

    assert {:error, %{"code" => "unauthorized"}} =
             Task.await(Task.async(fn -> Session.control(pid, request(2, "open")) end))

    assert {:ok, _} = Session.control(pid, request(2, "open"))

    assert {:error, %{"code" => "unsupported_operation"}} =
             Session.control(pid, request(3, "resume"))

    refute_received {:port, "resume", _, _}
  end

  test "the receiver releases exact credit, gaps and duplicate counts stay visible" do
    pid = active()
    assert :ok = Session.ingest(pid, @frame)
    assert_receive {:wotex_frame, ^pid, first, @frame}
    assert {:error, %{"code" => "original_retired"}} = Session.ingest(pid, @frame)
    assert :ok = Session.ingest(pid, Map.put(@frame, "sequence", "10"))
    assert_receive {:wotex_frame, ^pid, second, _}

    assert {:error, %{"code" => "capacity"}} =
             Session.ingest(pid, Map.put(@frame, "sequence", "11"))

    assert {:error, %{"code" => "capacity"}} = Session.control(pid, request(3, "pause"))

    assert {:ok, %{"status" => %{"streams" => [stream]}}} =
             Session.control(pid, request(4, "status"))

    assert stream["queued_bytes"] == 8
    assert stream["accepted_bytes"] == "8"
    assert stream["lost_frames"] == "2"
    assert stream["continuity"] == "gap"
    assert stream["duplicate_frames"] == "1"
    assert :ok = Session.release(pid, first)
    assert {:error, _} = Session.release(pid, first)
    assert :ok = Session.release(pid, second)
    assert {:ok, _} = Session.control(pid, request(5, "pause"))
    assert {:ok, _} = Session.control(pid, request(6, "resume"))
    assert {:error, %{"code" => "stale_epoch"}} = Session.ingest(pid, @frame)
    assert :ok = Session.send_frame(pid, Map.put(@frame, "stream_epoch", @next))
    assert_received {:port, :send, _, _}
    assert {:error, %{"code" => "stale_epoch"}} = Session.control(pid, request(7, "stop"))
    refute_received {:port, "stop", _, _}
  end

  test "a slow sender holds one slot while another session still delivers frames" do
    owner = self()

    opts =
      options(fn
        :send, normal ->
          receive do
            :accept -> normal
          end

        _, normal ->
          normal
      end)

    sender =
      spawn(fn ->
        receive do
          {:begin, pid} ->
            {:ok, _} = Session.control(pid, request(1, "open"))
            {:ok, _} = Session.control(pid, request(2, "start"))
            send(owner, {:sent, Session.send_frame(pid, @frame)})
            send(owner, {:repeated, Session.send_frame(pid, @frame)})
            send(owner, {:status, Session.control(pid, request(3, "status"))})
            Session.control(pid, request(4, "close"))
        end
      end)

    on_exit(fn -> Process.exit(sender, :kill) end)
    opts = put_in(opts, [:limits, "guard_poll_ms"], 500)
    slow = session(%{opts | owner: sender})
    other = active()
    send(sender, {:begin, slow})
    assert_receive {:port, :send, worker, false}, 1_000

    for _ <- 1..32 do
      assert {:error, %{"code" => "capacity"}} = Session.ingest(slow, @frame)
    end

    assert :ok = Session.ingest(other, @frame)
    assert_receive {:wotex_frame, ^other, token, @frame}
    assert :ok = Session.release(other, token)
    refute_received {:wotex_frame, ^slow, _, _}
    send(worker, :accept)
    assert_receive {:sent, :ok}, 1_000
    assert_receive {:repeated, {:error, %{"code" => "original_retired"}}}
    assert_receive {:status, {:ok, %{"status" => %{"streams" => [stream]}}}}
    assert stream["queued_bytes"] == 0
    assert stream["accepted_bytes"] == "4"
    assert stream["duplicate_frames"] == "1"
    assert stream["delivery"] == "local_acceptance"
    assert_receive {:port, :close, _, true}
    refute_received {:port, :send, _, _}
  end

  test "an expired send retires its session without retry or reported acceptance" do
    opts =
      options(fn
        :send, _ -> Process.sleep(:infinity)
        _, normal -> normal
      end)

    pid = active(opts)
    ref = Process.monitor(pid)
    assert {:error, %{"code" => "unknown_handoff"}} = Session.send_frame(pid, @frame)
    assert_received {:port, :send, worker, false}
    assert_receive {:port, :close, _, true}
    assert_receive {:DOWN, ^ref, :process, ^pid, :normal}
    refute Process.alive?(worker)
    assert {:error, %{"code" => "stale_epoch"}} = Session.send_frame(pid, @frame)
    refute_received {:port, :send, _, _}
    refute_received {:wotex_frame, _, _, _}
  end

  test "the producer cannot change directions, clock, flags or stream budget" do
    opts = options()
    d = Map.put(opts.descriptor, "direction", "receive")
    pid = active(%{opts | descriptor: d, profile: %{opts.profile | descriptor: d}})
    assert {:error, %{"code" => "unsupported_operation"}} = Session.send_frame(pid, @frame)

    assert {:error, %{"code" => "unsupported_format"}} =
             Session.ingest(pid, Map.put(@frame, "flags", ["keyframe"]))

    assert {:error, %{"code" => "clock_lost"}} =
             Session.ingest(pid, put_in(@frame, ["received_at", "clock_epoch"], @next))

    assert {:error, %{"code" => "capacity"}} =
             Session.ingest(pid, Map.put(@frame, "payload", :binary.copy("a", 9)))

    refute_received {:wotex_frame, _, _, _}
    refute_received {:port, :send, _, _}
  end

  test "a late sequence is not evidence of a duplicate in either direction" do
    pid = active()
    assert :ok = Session.ingest(pid, @frame)
    assert_receive {:wotex_frame, ^pid, first, @frame}
    assert :ok = Session.release(pid, first)
    assert :ok = Session.ingest(pid, Map.put(@frame, "sequence", "10"))
    assert :ok = Session.send_frame(pid, Map.put(@frame, "sequence", "8"))
    assert_receive {:wotex_frame, ^pid, _, %{"sequence" => "10"}}
    assert_receive {:port, :send, _, _}

    for sequence <- ["8", "9", "10"] do
      assert {:error, %{"code" => "original_retired"}} =
               Session.ingest(pid, Map.put(@frame, "sequence", sequence))
    end

    for sequence <- ["7", "8"] do
      assert {:error, %{"code" => "original_retired"}} =
               Session.send_frame(pid, Map.put(@frame, "sequence", sequence))
    end

    assert {:ok, %{"status" => %{"streams" => [stream]}}} =
             Session.control(pid, request(3, "status"))

    assert stream["duplicate_frames"] == "2"
    assert stream["lost_frames"] == "2"
    assert stream["accepted_bytes"] == "12"
    refute_received {:wotex_frame, ^pid, _, _}
    refute_received {:port, :send, _, _}
  end

  test "a guard must cover renewal and expiration cancels idle ingress" do
    opts = options()
    guard = fn _ -> {:ok, "installed", 1_999_999} end
    pid = active(%{opts | guard: guard})
    assert {:error, %{"code" => "unauthorized"}} = Session.control(pid, request(3, "renew"))
    assert_receive {:port, :close, _, true}
    refute_received {:port, "renew", _, _}
    time = :atomics.new(1, [])
    pid = active(%{opts | clock: fn -> {@clock, :atomics.get(time, 1)} end})
    :atomics.put(time, 1, 1_000_000)
    assert_receive {:wotex_stream_lost, ^pid, %{"code" => "unauthorized"}}, 500
    assert_receive {:port, :close, _, true}
  end

  test "a changed clock, missing grant, stale profile and forged status fail before prepare" do
    opts = options()

    for bad <- [
          nil,
          %{opts | restart: :permanent},
          put_in(opts, [:initial_status, "state"], "active"),
          %{opts | profile: nil},
          %{opts | binding: nil},
          put_in(opts, [:profile, :flags], ["decoded"]),
          put_in(opts, [:profile, :descriptor, "direction"], "receive")
        ] do
      assert {:error, _} = Session.start_link(bad)
    end

    for bad <- [%{opts | clock: fn -> {@next, 0} end}, %{opts | guard: fn _ -> :denied end}] do
      assert {:error, _} = Session.control(session(bad), request(1, "open"))
    end

    refute_received {:port, _, _, _}
  end

  test "the installed profile must match the descriptor including its numeric types" do
    for path <- [["maximum_frame_bytes"], ["clock", "rate_n"]] do
      opts =
        update_in(options(), [:profile, :descriptor, "tracks", Access.at(0) | path], &(&1 * 1.0))

      assert {:error, %{"code" => "unsupported_profile"}} = Session.start_link(opts)
    end

    refute_received {:port, _, _, _}
  end

  test "a close receipt with a floating queue count cannot confirm local release" do
    opts =
      options(fn
        :close, {:ok, result} ->
          {:ok, put_in(result, ["status", "streams", Access.at(0), "queued_bytes"], 0.0)}

        _, normal ->
          normal
      end)

    pid = active(opts)
    monitor = Process.monitor(pid)
    assert {:error, %{"code" => "cleanup_unconfirmed"}} = Session.control(pid, request(3, "close"))
    assert_receive {:DOWN, ^monitor, :process, ^pid, :normal}
    assert_received {:port, :close, _, true}
    refute_received {:port, :close, _, _}
  end

  test "an unrelated monitor signal cannot withdraw the session or interrupt a callback" do
    owner = self()

    opts =
      options(fn
        "start", context, normal ->
          send(context.session, {:DOWN, make_ref(), :process, owner, :normal})
          normal

        _, _, normal ->
          normal
      end)

    pid = active(opts)
    assert [{role_ref, ^owner}] = Map.to_list(:sys.get_state(pid).monitors)
    send(pid, {:DOWN, role_ref, :process, pid, :normal})
    send(pid, {:DOWN, make_ref(), :process, owner, :normal})
    assert {:ok, %{"status" => %{"state" => "active"}}} = Session.control(pid, request(3, "status"))
    assert {:ok, _} = Session.control(pid, request(4, "close"))
    assert_received {:port, :close, _, true}
    refute_received {:wotex_stream_lost, _, _}
  end

  test "two role losses retire the session with one uninterrupted local release" do
    producer = spawn(fn -> Process.sleep(:infinity) end)
    receiver = spawn(fn -> Process.sleep(:infinity) end)
    observer = self()

    opts =
      options(fn
        :close, normal ->
          send(observer, {:releasing, self()})

          receive do
            :release -> normal
          end

        _, normal ->
          normal
      end)

    pid = active(%{opts | producer: producer, receiver: receiver})
    monitor = Process.monitor(pid)
    :ok = :sys.suspend(pid)

    try do
      for peer <- [producer, receiver] do
        lost = Process.monitor(peer)
        Process.exit(peer, :kill)
        assert_receive {:DOWN, ^lost, :process, ^peer, :killed}
      end
    after
      :sys.resume(pid)
    end

    assert_receive {:wotex_stream_lost, ^pid, %{"code" => "source_lost"}}
    assert_receive {:releasing, worker}
    send(worker, :release)
    assert_receive {:DOWN, ^monitor, :process, ^pid, :normal}
    assert_received {:port, :close, ^worker, true}
    refute_received {:port, :close, _, _}
    refute_received {:wotex_stream_lost, ^pid, _}
  end

  test "a local release that never confirms is cancelled and cannot be replayed" do
    opts =
      options(fn
        :close, _ -> Process.sleep(:infinity)
        _, normal -> normal
      end)

    pid = active(put_in(opts, [:limits, "cleanup_ms"], 20))
    session = Process.monitor(pid)
    original = request(3, "close")
    assert {:error, %{"code" => "cleanup_unconfirmed"}} = Session.control(pid, original)
    assert_received {:port, :close, worker, true}
    assert_receive {:DOWN, ^session, :process, ^pid, :normal}
    refute Process.alive?(worker)
    assert {:error, %{"code" => "stale_epoch"}} = Session.control(pid, original)
    refute_received {:port, :close, _, _}
  end

  test "a blocked start is retired without replay on receiver loss" do
    receiver = spawn(fn -> Process.sleep(:infinity) end)

    opts =
      options(fn
        "start", _ ->
          Process.exit(receiver, :kill)
          Process.sleep(:infinity)

        _, normal ->
          normal
      end)

    pid = session(%{opts | receiver: receiver})
    assert {:ok, _} = Session.control(pid, request(1, "open"))
    assert_retirement(pid, "source_lost", :killed)
  end

  test "a timed out worker retires before local release starts" do
    opts =
      options(fn
        "start", _ -> Process.sleep(:infinity)
        _, normal -> normal
      end)

    pid = session(opts)
    assert {:ok, _} = Session.control(pid, request(1, "open"))
    assert_retirement(pid, "unknown_handoff", :killed)
  end

  test "a rejected handoff and its local release both await normal worker exit" do
    opts =
      options(fn
        "start", _ -> :invalid
        _, normal -> normal
      end)

    pid = session(opts)
    assert {:ok, _} = Session.control(pid, request(1, "open"))
    assert_retirement(pid, "protocol_error", :normal)
  end

  test "a worker that exits without returning cannot report a successful handoff" do
    opts =
      options(fn
        "start", _ -> Process.exit(self(), :kill)
        _, normal -> normal
      end)

    pid = session(opts)
    assert {:ok, _} = Session.control(pid, request(1, "open"))
    assert_retirement(pid, "protocol_error", :killed)
  end

  defp assert_retirement(pid, code, reason) do
    trace = :trace.session_create(__MODULE__, self(), [])

    try do
      1 = :trace.process(trace, pid, true, [:receive, :procs])
      assert {:error, %{"code" => ^code}} = Session.control(pid, request(2, "start"))
      assert_received {:port, "start", worker, false}
      assert_received {:port, :close, release, true}
      refute_received {:port, "start", _, _}
      refute_received {:port, :close, _, _}
      ack = :trace.delivered(trace, pid)
      assert_receive {:trace_delivered, ^pid, ^ack}, 1_000

      # Observe the session's own monitor, in order. Checking liveness after
      # control returns cannot tell whether the two callbacks overlapped.
      assert [
               {:trace, ^pid, :receive, {:DOWN, _, :process, ^worker, ^reason}},
               {:trace, ^pid, :spawn, ^release, _},
               {:trace, ^pid, :receive, {:DOWN, _, :process, ^release, :normal}}
             ] =
               self()
               |> Process.info(:messages)
               |> elem(1)
               |> Enum.filter(fn
                 {:trace, ^pid, :receive, {:DOWN, _, :process, child, _}} ->
                   child in [worker, release]

                 {:trace, ^pid, :spawn, ^release, _} ->
                   true

                 _ ->
                   false
               end)
    after
      :trace.session_destroy(trace)
    end
  end

  test "exceptions, unknown output, short send, status substitution and timeout retire the local handle" do
    for {op, action, code} <- [
          {:open, fn -> raise "private" end, "protocol_error"},
          {"start", fn -> Process.sleep(:infinity) end, "unknown_handoff"},
          {:open, fn -> {:error, %{"code" => "source_lost", "path" => []}} end, "source_lost"},
          {:prepare, fn -> {:error, "private"} end, "protocol_error"},
          {:send, fn -> {:ok, 1} end, "protocol_error"},
          {:status, fn -> {:ok, Map.put(@v["status"], "session_epoch", @next)} end,
           "protocol_error"},
          {:close, fn -> :invalid end, "cleanup_unconfirmed"}
        ] do
      opts =
        options(fn
          ^op, _ -> action.()
          _, normal -> normal
        end)

      result =
        case op do
          :send ->
            Session.send_frame(active(opts), @frame)

          :status ->
            Session.control(active(opts), request(3, "status"))

          :close ->
            Session.control(active(opts), request(3, "close"))

          "start" ->
            pid = session(opts)
            {:ok, _} = Session.control(pid, request(1, "open"))
            Session.control(pid, request(2, "start"))

          _ ->
            Session.control(session(opts), request(1, "open"))
        end

      assert {:error, %{"code" => ^code, "path" => []}} = result
      refute inspect(result) =~ "private"
    end
  end

  test "a second session remains usable after owner death and failed local release" do
    pid = active()
    owner = self()

    opts =
      options(fn
        :close, _ -> {:ok, %{}}
        _, reply -> reply
      end)

    child =
      spawn(fn ->
        receive do
          {:open, other, original} ->
            send(owner, Session.control(other, original))
            Process.sleep(:infinity)
        end
      end)

    other = session(%{opts | owner: child})
    monitor = Process.monitor(other)
    send(child, {:open, other, request(1, "open")})
    assert_receive {:ok, %{"disposition" => "reported"}}
    Process.exit(child, :kill)
    assert_receive {:DOWN, ^monitor, :process, ^other, :normal}
    assert_receive {:port, :close, _, true}
    assert {:ok, _} = Session.control(pid, request(3, "status"))
    assert {:ok, _} = Session.control(pid, request(4, "close"))
    assert_receive {:port, :close, _, true}
    refute_received {:port, :close, _, _}
  end

  test "closing before open, expired close and unsupported profile controls do no I/O" do
    opts = put_in(options(), [:profile, :operations], ["close", "open"])
    pid = session(opts)

    assert {:error, %{"code" => "unsupported_operation"}} =
             Session.control(pid, request(1, "start"))

    assert {:error, %{"code" => "deadline"}} =
             Session.control(pid, Map.put(request(2, "close"), "deadline_us", "0"))

    assert {:ok, %{"disposition" => "closed"}} = Session.control(pid, request(3, "close"))
    refute_received {:port, _, _, _}
  end

  test "a pending control holds the only admission slot and a malformed result retires it" do
    owner = self()

    opts =
      options(fn
        "start", {:ok, result} ->
          receive do
            :continue -> {:ok, Map.put(result, "request_sequence", "3")}
          end

        _, normal ->
          normal
      end)

    producer =
      spawn(fn ->
        receive do
          {:session, pid, frame} ->
            worker =
              receive do
                {:port, "start", worker, false} -> worker
              end

            send(owner, {:ingress, Session.ingest(pid, frame)})
            send(worker, :continue)
            Process.sleep(:infinity)
        end
      end)

    on_exit(fn -> Process.exit(producer, :kill) end)
    opts = put_in(opts, [:limits, "guard_poll_ms"], 500)
    {Peer, {_, handler}} = opts.binding
    opts = %{opts | binding: {Peer, {producer, handler}}}
    pid = session(%{opts | producer: producer})
    assert {:ok, _} = Session.control(pid, request(1, "open"))
    send(producer, {:session, pid, @frame})
    assert {:error, %{"code" => "protocol_error"}} = Session.control(pid, request(2, "start"))
    assert_receive {:ingress, {:error, %{"code" => "capacity"}}}
    refute_received {:wotex_frame, _, _, _}
  end

  test "late start and lost guard withdraw delivery without a repeated control" do
    time = :atomics.new(1, [])

    opts =
      options(fn
        "start", normal ->
          :atomics.put(time, 1, 800_000)
          normal

        _, normal ->
          normal
      end)

    pid = session(%{opts | clock: fn -> {@clock, :atomics.get(time, 1)} end})
    assert {:ok, _} = Session.control(pid, request(1, "open"))
    assert {:error, %{"code" => "deadline"}} = Session.control(pid, request(2, "start"))
    assert_received {:port, "start", _, false}
    refute_received {:port, "start", _, _}
    assert_received {:port, :close, _, true}

    guard = fn
      "receive" -> :revoked
      _ -> {:ok, "installed", 2_000_000}
    end

    pid = active(%{options() | guard: guard})
    assert {:error, %{"code" => "unauthorized"}} = Session.ingest(pid, @frame)
    refute_received {:wotex_frame, _, _, _}
  end

  test "a crash in the replacement epoch source cannot resume the previous stream" do
    pid = active(%{options() | next_epochs: fn _ -> exit(:failed) end})
    assert {:error, %{"code" => "source_lost"}} = Session.control(pid, request(3, "stop"))
    refute_received {:port, "stop", _, _}
    assert_received {:port, :close, _, true}
  end

  test "a retained original and its replay keep only the request ID bytes" do
    pid = session()
    id = binary_part(:binary.copy("r", 4096), 7, 128)
    assert :binary.referenced_byte_size(id) == 4096
    original = Map.put(request(1, "open"), "request_id", id)

    for submitted <- [original, Map.put(original, "request_id", :binary.copy(id))] do
      assert {:ok, %{"request_id" => retained}} = Session.control(pid, submitted)
      assert retained == id
      assert :binary.referenced_byte_size(retained) == 128
    end

    assert_received {:port, :open, _, _}
    refute_received {:port, :open, _, _}
  end

  test "initial and callback status references cannot pin a larger source document" do
    uri = binary_part("urn:" <> :binary.copy("x", 4092), 0, 128)
    assert :binary.referenced_byte_size(uri) == 4096
    ref = Map.put(@v["descriptor"]["profile"], "id", uri)

    opts =
      options(fn
        :status, {:ok, status} ->
          {:ok, put_in(status, ["streams", Access.at(0), "clock_correlation_ref"], ref)}

        _, normal ->
          normal
      end)

    descriptor = Map.put(opts.descriptor, "profile", ref)

    pid =
      session(%{
        opts
        | descriptor: descriptor,
          profile: %{opts.profile | descriptor: descriptor},
          initial_status: Map.put(opts.initial_status, "profile", ref)
      })

    assert {:ok, %{"status" => ready}} = Session.control(pid, request(1, "open"))
    assert ready["profile"] == ref
    assert :binary.referenced_byte_size(ready["profile"]["id"]) == 128

    assert {:ok, %{"status" => %{"streams" => [stream]}}} =
             Session.control(pid, request(2, "status"))

    assert stream["clock_correlation_ref"] == ref
    assert :binary.referenced_byte_size(stream["clock_correlation_ref"]["id"]) == 128
  end

  test "a frame cannot retain an oversized backing binary and total credit spans tracks" do
    opts = options()
    [track] = opts.descriptor["tracks"]
    [stream] = opts.initial_status["streams"]
    large_track = Map.put(track, "maximum_frame_bytes", 128)
    d = Map.put(opts.descriptor, "tracks", [large_track, Map.put(track, "id", @next)])
    initial = Map.put(opts.initial_status, "streams", [stream, Map.put(stream, "stream_id", @next)])

    limits = %{
      opts.limits
      | "max_frame_bytes" => 128,
        "max_stream_queue_bytes" => 128,
        "max_total_queue_bytes" => 130
    }

    pid =
      active(%{
        opts
        | descriptor: d,
          profile: %{opts.profile | descriptor: d},
          initial_status: initial,
          limits: limits
      })

    # Small heap binaries can be copied by the VM when sliced. Start with
    # a real reference into a larger packet on both supported OTP lanes.
    slice = binary_part(:binary.copy("a", 4096), 1, 128)
    assert :binary.referenced_byte_size(slice) == 4096
    assert :ok = Session.ingest(pid, Map.put(@frame, "payload", slice))
    assert_receive {:wotex_frame, ^pid, token, first}
    assert first["payload"] == slice
    assert :binary.referenced_byte_size(first["payload"]) == 128
    second = Map.put(@frame, "stream_id", @next)
    assert {:error, %{"code" => "capacity"}} = Session.ingest(pid, second)
    assert :ok = Session.release(pid, token)
    assert :ok = Session.ingest(pid, second)
    assert_receive {:wotex_frame, ^pid, _, ^second}
  end

  test "a control whose reply cannot fit never opens the source" do
    opts = put_in(options(), [:limits, "max_control_bytes"], 900)
    pid = session(opts)
    assert {:error, %{"code" => "capacity"}} = Session.control(pid, request(1, "open"))
    refute_received {:port, _, _, _}
  end

  test "the active result must fit before handing off start" do
    opts = options()
    id = String.duplicate("s", 128)
    original = Map.put(request(2, "start"), "request_id", id)

    ready = %{
      "request_id" => id,
      "request_sequence" => "2",
      "session_id" => opts.initial_status["session_id"],
      "session_epoch" => opts.initial_status["session_epoch"],
      "disposition" => "reported",
      "status" => opts.initial_status,
      "error" => nil
    }

    budget = byte_size(JSON.encode!(ready))
    pid = session(put_in(opts, [:limits, "max_control_bytes"], budget))
    assert {:ok, _} = Session.control(pid, request(1, "open"))
    assert {:error, %{"code" => "capacity"}} = Session.control(pid, original)
    assert {:error, %{"code" => "capacity"}} = Session.control(pid, original)
    refute_received {:port, "start", _, _}
    assert {:ok, _} = Session.control(pid, request(3, "start"))
    assert_receive {:port, "start", _, _}

    exact = session(put_in(opts, [:limits, "max_control_bytes"], budget + 1))
    assert {:ok, _} = Session.control(exact, request(1, "open"))
    assert {:ok, result} = Session.control(exact, original)
    assert byte_size(JSON.encode!(result)) == budget + 1
    assert_receive {:port, "start", _, _}
  end

  test "a takeover status survives a subsequent local-only close" do
    opts =
      options(fn
        :status, {:ok, status} ->
          {:ok, put_in(status, ["streams", Access.at(0), "remote_tail", "ownership"], "taken_over")}

        _, normal ->
          normal
      end)

    pid = active(opts)

    assert {:ok, %{"status" => %{"streams" => [stream]}}} =
             Session.control(pid, request(3, "status"))

    assert stream["remote_tail"] == %{"bound_us" => nil, "ownership" => "taken_over"}
    assert {:ok, _} = Session.control(pid, request(4, "close"))
    assert_received {:port, :close, _, true}
    refute_received {:port, "stop", _, _}
  end
end
