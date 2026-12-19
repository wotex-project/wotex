Code.require_file("../support/webrtc_session.exs", __DIR__)

defmodule WotexStreamsArchiveConsumer.WebRTCTest do
  @moduledoc false

  use ExUnit.Case

  alias Wotex.Streams.{Registration, Session, WebRTC}
  alias WotexStreamsArchiveConsumer.Channel

  @inputs JSON.decode!(File.read!(Path.join(__DIR__, "inputs.json")))
  @capture File.read!(Path.join(__DIR__, "../support/webrtc_peer.json"))
  @peers JSON.decode!(@capture)
  @pin Channel.pin(@inputs)
  @deny {:error, %{"code" => "unauthorized", "path" => []}}

  defp configuration(n, current, released \\ :ok) do
    owner = self()

    observe = fn session, op ->
      send(owner, {:observed, session, op})
      {:ok, current.(op), Channel.now() + 45_000_000}
    end

    release = fn connection, ctx ->
      send(
        owner,
        {:detach, ctx.session, connection, ctx.local_only, ctx.deadline_us >= Channel.now()}
      )

      released
    end

    Channel.options(@pin, n, observe, release)
  end

  defp closed(pid, n) do
    monitor = Process.monitor(pid)
    connection = Channel.association(n)["connection_ref"]
    assert_receive {:detach, ^pid, ^connection, true, true}
    assert_receive {:DOWN, ^monitor, :process, ^pid, _}, 1000
    refute_received {:detach, ^pid, _, _, _}
  end

  defp active(n, config) do
    pid = start_supervised!(Session.child_spec(config))
    assert {:ok, %{"status" => %{"state" => "ready"}}} = Channel.command(pid, n, 1, "open")
    assert {:ok, %{"status" => %{"state" => "active"}}} = Channel.command(pid, n, 2, "start")
    pid
  end

  defp record(n), do: Enum.fetch!(@peers["connections"], n - 1)
  defp seen(n), do: Channel.observation(@peers, record(n))
  defp digest(bytes), do: Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)

  test "independent installed references and contract selection precede any attachment" do
    assert WebRTC.registration() === @pin
    assert digest(@capture) == @inputs["peer"]

    assert digest(File.read!(Path.join(__DIR__, "../support/webrtc_session.exs"))) ==
             @inputs["session"]

    for directory <- ~w(schemas vectors) do
      key = if directory == "schemas", do: "schema", else: "vectors"
      bytes = File.read!(Application.app_dir(:wotex_streams, "priv/#{directory}/webrtc.json"))
      assert digest(bytes) == @inputs[key]
    end

    o = configuration(1, fn _ -> seen(1) end)
    assert {:ok, @pin} = Registration.new(@pin, o.limits)

    for op <- @pin["operations"] do
      assert :ok = Registration.check(@pin, WebRTC.registration(), o.descriptor, op, o.limits)
    end

    for key <-
          ~w(profile implementation_ref parameter_schema security_contract timing_contract resource_contract lifecycle_contract vector_ref) do
      different = put_in(@pin, [key, "version"], "1.0.0")

      assert {:error, %{"code" => "stale_basis"}} =
               WebRTC.install(different, o.descriptor, o.limits, nil, nil)
    end

    refute_received {:observed, _, _}
  end

  test "two fresh browser connections deliver the recorded message and retire separately" do
    assert @peers["fresh"] == [true, true]

    for n <- [1, 2] do
      recorded = record(n)
      assert recorded["native-open"]["confirmed"]
      assert recorded["native-closed"] == [n, "closed"]
      assert recorded["browser"]["closed"] == ["closed", "closed"]
      assert recorded["browser"]["confirmed"]
      bytes = for i <- 0..1023, into: <<>>, do: <<rem(i + n, 256)>>
      assert digest(bytes) == recorded["browser"]["sha256"]
      pid = active(n, configuration(n, fn _ -> seen(n) end))

      if n == 2 do
        assert {:error, %{"code" => "stale_epoch"}} =
                 Session.ingest(pid, Channel.frame(1, 1, bytes))

        refute_received {:wotex_frame, ^pid, _, _}
      end

      frame = Channel.frame(n, 1, bytes)
      assert :ok = Session.ingest(pid, frame)
      assert_received {:observed, ^pid, "receive"}
      assert_receive {:wotex_frame, ^pid, token, ^frame}
      assert {:error, %{"code" => "capacity"}} = Session.ingest(pid, Channel.frame(n, 2, <<>>))
      assert :ok = Session.release(pid, token)
      assert {:ok, %{"status" => %{"streams" => [stream]}}} = Channel.command(pid, n, 3, "status")
      assert stream["queued_bytes"] == 0
      assert stream["accepted_bytes"] == "1024"
      assert stream["continuity"] == "baseline"
      assert stream["remote_tail"] == %{"bound_us" => nil, "ownership" => "unknown"}
      assert {:ok, %{"disposition" => "closed"}} = Channel.command(pid, n, 4, "close")
      closed(pid, n)
    end
  end

  test "legacy signaling and missing negotiation or keying cannot open" do
    ok = seen(1)
    legacy = Map.merge(record(1), Map.take(@peers["legacy"], ~w(offer answer)))
    software = Map.put(@peers, "native", @peers["legacy"]["native"])
    older = Channel.observation(software, legacy)
    assert older["negotiation"]["transport"] == "DTLS/SCTP"

    for other <- [
          older,
          Map.delete(ok, "negotiation"),
          Map.delete(ok, "native"),
          put_in(ok, ["transport", "fingerprint"], "missing"),
          put_in(ok, ["transport", "dtls"], "connecting"),
          put_in(ok, ["channel", "max_lifetime_ms"], 500)
        ] do
      pid = start_supervised!(Session.child_spec(configuration(1, fn _ -> other end)))
      assert @deny == Channel.command(pid, 1, 1, "open")
      refute_received {:detach, ^pid, _, _, _}
    end
  end

  test "a complete message on a failed native path cannot become delivery" do
    failed = @peers["disagreement"]
    assert failed["browser"] == record(2)["browser"]
    assert failed["native-open"]["ice"] == "failed"
    assert failed["native-open"]["confirmed"]
    sample = Channel.observation(@peers, failed)
    assert Map.delete(sample, "native") == Map.delete(seen(2), "native")

    o =
      configuration(2, fn
        "receive" -> sample
        _ -> seen(2)
      end)

    pid = active(2, o)
    payload = for i <- 0..1023, into: <<>>, do: <<rem(i + 2, 256)>>
    assert failed["browser"]["sha256"] == digest(payload)
    assert @deny == Session.ingest(pid, Channel.frame(2, 1, payload))
    refute_received {:wotex_frame, ^pid, _, _}
    closed(pid, 2)
  end

  test "every association reference, the nominated route and the channel gate delivery" do
    ok = seen(1)

    changed =
      for {key, value} <- Channel.association(2), do: put_in(ok, ["association", key], value)

    refused = [
      put_in(ok, ["path", "local"], "relay"),
      put_in(ok, ["path", "remote"], "relay"),
      put_in(ok, ["path", "protocol"], "tcp"),
      put_in(ok, ["path", "nominated"], 2),
      put_in(ok, ["channel", "count"], 2),
      put_in(ok, ["channel", "id"], 0),
      put_in(ok, ["channel", "order"], "unordered"),
      put_in(ok, ["channel", "opening"], "negotiated"),
      put_in(ok, ["channel", "protocol"], "wotex.binary.v2")
    ]

    for denied <- refused ++ changed do
      pid =
        active(
          1,
          configuration(1, fn
            "receive" -> denied
            _ -> ok
          end)
        )

      assert @deny == Session.ingest(pid, Channel.frame(1, 1, <<1>>))
      refute_received {:wotex_frame, ^pid, _, _}
      closed(pid, 1)
    end
  end

  test "renewal cannot extend a lost path and uncertain cleanup remains fenced" do
    pid =
      active(
        1,
        configuration(1, fn
          "renew" -> seen(2)
          _ -> seen(1)
        end)
      )

    assert @deny == Channel.command(pid, 1, 3, "renew")
    closed(pid, 1)
    second = active(2, configuration(2, fn _ -> seen(2) end, :error))
    assert {:error, %{"code" => "cleanup_unconfirmed"}} = Channel.command(second, 2, 3, "close")
    closed(second, 2)
  end
end
