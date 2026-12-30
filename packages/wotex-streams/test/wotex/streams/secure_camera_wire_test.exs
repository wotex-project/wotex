Code.require_file("../../support/secure_camera.exs", __DIR__)

defmodule Wotex.Streams.SecureCameraWireTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Streams.LiveCamera.Wire, as: Framing
  alias Wotex.Streams.SecureCamera.{Media, Presentation, Route, Wire}
  alias Wotex.Streams.SecureCameraPeer, as: Peer

  @uri "rtsps://192.0.2.1:8554/test"
  @session {"trial-7", 55}
  @vector JSON.decode!(
            File.read!(Application.app_dir(:wotex_streams, "priv/vectors/secure-camera.json"))
          )
  @failure {:error, %{"code" => "protocol_error", "path" => []}}

  defp route(offer \\ "avp") do
    %Route{
      input: %{"uri" => @uri, "track" => "trackID=0", "offer" => offer},
      address: {192, 0, 2, 1},
      port: 8554,
      leaf: <<0::256>>
    }
  end

  defp session(n) when n in [1, 2], do: nil
  defp session(_), do: @session

  test "WST04-T1 the registration binds the schema, vectors and implementation independently" do
    for {name, camera} <- [
          {"live-camera", Wotex.Streams.LiveCamera},
          {"secure-camera", Wotex.Streams.SecureCamera}
        ] do
      schema = File.read!(Application.app_dir(:wotex_streams, "priv/schemas/#{name}.json"))
      vectors = File.read!(Application.app_dir(:wotex_streams, "priv/vectors/#{name}.json"))
      digest = fn bytes -> Base.encode16(:crypto.hash(:sha256, bytes), case: :lower) end
      rules = Wotex.Streams.LiveCamera.Profile.build(schema, vectors, ["one", ["two"]])
      actual = camera.registration()

      assert actual["profile"]["sha256"] == digest.(schema)
      assert actual["vector_ref"]["sha256"] == digest.(vectors)
      assert rules.registration["implementation_ref"]["sha256"] == digest.("onetwo")

      assert put_in(actual, ["implementation_ref", "sha256"], digest.("onetwo")) ==
               rules.registration

      assert [rules.format] == actual["format_contracts"]
      assert [rules.role] == actual["roles"]
      assert rules.rate == 90_000
      assert rules.maximum == JSON.decode!(schema)["resource_contract"]["max_payload_bytes"]
    end
  end

  test "WST04-T3 all prefixes are incomplete and complete replies are unambiguous" do
    for offer <- ["avp", "tls-interleaved"], n <- 1..4 do
      data = Peer.response(n, @uri, offer: offer)
      route = route(offer)
      camera = session(n)

      for i <- 0..(byte_size(data) - 1) do
        assert :more == Wire.response(binary_part(data, 0, i), n, route, camera)
      end

      assert {:ok, _, ""} = Wire.response(data, n, route, camera)

      for changed <- [
            Peer.response(n, @uri, offer: offer, wrong_seq: n),
            String.replace(data, "200 OK", "302 Found"),
            String.replace(data, "CSeq:", "CSeq:\n"),
            String.replace(data, "Server: test", "Server: x\r\nserver: y"),
            String.replace(data, "Server: test", "Server: test\r\nCSEQ: #{n}"),
            String.replace(data, "Server: test", "Unknown: value"),
            String.replace(data, "Server: test", "Server: "),
            String.replace(data, "Server: test", "Server:no-space")
          ] do
        assert @failure == Wire.response(changed, n, route, camera)
      end

      if n == 3 do
        assert {:ok, nil, "$"} = Wire.response(data <> "$", n, route, camera)
      else
        assert @failure == Wire.response(data <> "$", n, route, camera)
      end
    end

    for size <- [2048, 8200, 32_769] do
      assert @failure == Wire.response(:binary.copy("a", size), 1, route(), nil)
    end
  end

  test "WST04-T3 validate endpoint, packetization and control segment independently" do
    describe = Peer.response(1, @uri)
    [_, sdp] = :binary.split(describe, "\r\n\r\n")
    tls = Peer.response(1, @uri, offer: "tls-interleaved")
    [_, other] = :binary.split(tls, "\r\n\r\n")
    refute Presentation.valid?(other, route())
    refute Presentation.valid?(sdp, route("tls-interleaved"))

    for changed <- ["AA%!DA==", "A===", "A=B=", "AA", String.duplicate("A", 1540)] do
      refute Presentation.valid?(
               String.replace(other, "AQIDBA==", changed),
               route("tls-interleaved")
             )
    end

    assert Presentation.valid?(String.replace(sdp, "127.0.0.1", "192.0.2.1"), route())

    for changed <- ["192.0.2.2", "192.000.2.1", "192.0.2.1:8554", "localhost"] do
      refute Presentation.valid?(String.replace(sdp, "127.0.0.1", changed), route())
    end

    assert @failure == Wire.response(String.replace(describe, @uri, @uri <> "2"), 1, route(), nil)
    format = "; profile-level-id=42C00A; sprop-parameter-sets=Z0LACg==,aAE="
    full = String.replace(sdp, "mode=1", "mode=1" <> format)
    assert Presentation.valid?(full, route())

    for {old, new} <- [
          {"trackID=0", "trackID=1"},
          {"video", "audio"},
          {"90000", "8000"},
          {"mode=1", "mode=0"},
          {"42C00A", "FFFFFF"},
          {"aAE=", "Z0I="},
          {"Z0LACg==", ""},
          {"Z0LACg==", "!invalid"},
          {"42C00A", "AA"},
          {"trackID=0", "rtsps://192.0.2.2/a"},
          {"aAE=", "aAE=,aAE="},
          {"s=Fixture", "s="},
          {"IN IP4 0.0.0.0", "IN IP4 192.0.2.1"}
        ] do
      refute Presentation.valid?(String.replace(full, old, new), route())
    end
  end

  test "WST04-T3 SETUP binds session, timeout and SSRC, PLAY may bind a complete pair" do
    setup = Peer.response(2, @uri)
    assert {:ok, {"trial-7", 55, 0x1234ABCD}, ""} = Wire.response(setup, 2, route(), nil)

    for {old, new} <- [
          {"1234ABCD", "00000000"},
          {"1234ABCD", "123400XY"},
          {"1234ABCD", "1234"},
          {"0-1", "2-3"},
          {"TCP", "UDP"},
          {"unicast", "multicast"},
          {"timeout=55", "timeout=0"},
          {"timeout=55", "timeout=003"},
          {"timeout=55", "timeout=3601"},
          {"trial-7", ""},
          {"trial-7", "a;extra"}
        ] do
      assert @failure == Wire.response(String.replace(setup, old, new), 2, route(), nil)
    end

    play = Peer.response(3, @uri)

    for changed <- [
          String.replace(play, "trial-7", "other"),
          String.replace(play, "55\r\nRTP", "54\r\nRTP"),
          String.replace(play, @uri, @uri <> "2")
        ] do
      assert @failure == Wire.response(changed, 3, route(), @session)
    end

    exact = Peer.response(3, @uri, baseline: ";seq=65535;rtptime=4294967295")
    assert {:ok, {65_535, 0xFFFF_FFFF}, ""} = Wire.response(exact, 3, route(), @session)

    for extra <- [
          ";seq=1",
          ";rtptime=1",
          ";seq=1;rtptime=",
          ";seq=65536;rtptime=9",
          ";seq=01;rtptime=2",
          ";seq=-1;rtptime=2",
          ";seq=1;rtptime=4294967296",
          ";seq=1;rtptime=12345678901"
        ] do
      assert @failure ==
               Wire.response(Peer.response(3, @uri, baseline: extra), 3, route(), @session)
    end

    for {id, valid} <- [{"trial-7", true}, {"expired", false}] do
      data = String.replace(Peer.response(4, @uri), "Server: test", "Session: " <> id)
      assert match?({:ok, nil, ""}, Wire.response(data, 4, route(), @session)) == valid
    end
  end

  test "WST04-T3 interleaving bounds remain distinct from the original profile" do
    for channel <- [0, 1], size <- [13, 1442, 1500] do
      payload = :binary.copy("x", size)
      data = Peer.frame(payload, channel)

      for i <- 0..(byte_size(data) - 1) do
        assert :more == Framing.packet(binary_part(data, 0, i), 1500)
      end

      assert {:ok, _, ^payload, "tail"} = Framing.packet(data <> "tail", 1500)
      if size > 1200, do: assert(@failure == Framing.packet(data))
    end

    for data <- [<<36, 0, 0, 12>>, <<36, 1, 0, 0>>, <<36, 0, 1501::16>>, <<36, 2>>],
        do: assert(@failure == Framing.packet(data, 1500))
  end

  test "WST04-T4 opaque packets have structural bounds and do not imply reassembly" do
    for hex <- @vector["payloads"], do: assert(Media.payload?(Base.decode16!(hex)))
    for hex <- @vector["refused_payloads"], do: refute(Media.payload?(Base.decode16!(hex)))
    refute Media.payload?(<<0x18, 2::16, 0x67, 1>>)
    refute Media.payload?(<<0x78>> <> :binary.copy(<<2::16, 0x67, 1>>, 33))
    assert Media.payload?(<<0x78>> <> :binary.copy(<<2::16, 0x67, 1>>, 32))
  end

  test "WST04-T3 only waiting media can precede a stop, never an unsolicited acknowledgement" do
    packet = Peer.frame(Base.decode16!(hd(@vector["packets"])))
    report = Peer.frame(Base.decode16!(@vector["report"]), 1)

    for i <- 0..(byte_size(packet) - 1) do
      prefix = binary_part(packet, 0, i)
      assert {:ok, ^prefix, 2} = Wire.quiesce(report <> packet <> prefix, 0)
    end

    for tail <- ["R", Peer.response(4, @uri), <<36, 2>>, <<36, 0, 0, 1>>, :binary.copy("a", 32_768)] do
      assert @failure == Wire.quiesce(packet <> tail, 0)
    end

    assert {:ok, "", 512} = Wire.quiesce(report, 511)
    assert {:error, %{"code" => "capacity"}} = Wire.quiesce(packet <> report, 511)
  end
end
