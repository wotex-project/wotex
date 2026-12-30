Code.require_file("support/camera_containers.exs", __DIR__)

defmodule Wotex.Streams.Check.Archive do
  @moduledoc """
  Builds a package archive or reads an explicitly pinned archive and exercises it
  through seven isolated Mix consumers with no live source path dependency.
  """

  @prefix "wotex-streams-archive."
  @required ~w(.formatter.exs CHANGELOG.md LICENSE NOTICE README.md usage-rules.md mix.exs)
  @forbidden ~r{(^|/)(\.check\.exs|\.agents|\.claude|\.codex|\.git|\.github|AGENTS\.md|CLAUDE\.md|bin|cover|deps|doc|docs|mix\.lock|test|_build)(/|$)}

  @spec main() :: :ok
  def main do
    workspace =
      Path.join(System.tmp_dir!(), @prefix <> Base.url_encode64(:crypto.strong_rand_bytes(16)))

    File.mkdir!(workspace)

    try do
      {camera?, arguments} =
        case System.argv() do
          ["--camera" | rest] -> {true, rest}
          rest -> {false, rest}
        end

      bytes = read_archive!(arguments, workspace)
      members = inspect_archive!(bytes)
      extracted = Path.join(workspace, "extracted")

      # Only write the regular files already compared with this checkout.
      for {name, content} <- members do
        target = Path.join(extracted, List.to_string(name))
        File.mkdir_p!(Path.dirname(target))
        File.write!(target, content, [:exclusive])
      end

      for {name, count} <- [
            {"rtp", 8},
            {"waveform", 6},
            {"rtsp", 6},
            {"live_camera", 14},
            {"secure_camera", 17},
            {"webrtc", 7},
            {"sendspin", 7}
          ] do
        consumer = Path.join(workspace, name)
        write_consumer!(consumer, extracted, name)
        run!("mix", ["deps.get"], consumer, release_env())
        run!("mix", ["compile", "--warnings-as-errors"], consumer, release_env())

        run!(
          "mix",
          ["test", "--no-start", "--no-compile", "--warnings-as-errors"],
          consumer,
          release_env()
        )

        unless File.read!(Path.join(consumer, "suite-count")) == Integer.to_string(count),
          do: raise("incomplete #{name} consumer suite")

        if camera? and name == "secure_camera" do
          Wotex.Streams.Check.CameraContainers.run!(
            consumer,
            extracted,
            identities(name, extracted)
          )
        end

        IO.puts("#{name} consumer sha256=#{digest("test/support/#{name}_consumer.exs")}")
      end

      IO.puts("wotex_streams archive sha256=#{sha256(bytes)}")
      :ok
    after
      File.rm_rf!(workspace)
    end
  end

  defp read_archive!([], workspace) do
    path = Path.join(workspace, "wotex_streams-0.1.0.tar")
    run!("mix", ["hex.build", "--output", path], File.cwd!(), release_env())
    File.read!(path)
  end

  defp read_archive!(["--archive", path, "--sha256", pin], _) do
    unless Path.type(path) == :absolute, do: invalid_arguments!()
    bytes = File.read!(path)
    unless sha256(bytes) == pin, do: raise("archive SHA-256 mismatch")
    bytes
  end

  defp read_archive!(_, _), do: invalid_arguments!()
  defp invalid_arguments!, do: raise("expected --archive ABSOLUTE_PATH --sha256 DIGEST")

  defp inspect_archive!(bytes) do
    outer = files!(bytes, [])
    expected = ~w(CHECKSUM VERSION contents.tar.gz metadata.config)c

    unless Enum.sort(Enum.map(outer, &elem(&1, 0))) == expected,
      do: raise("invalid Hex archive inventory")

    %{
      ~c"CHECKSUM" => checksum,
      ~c"VERSION" => "3",
      ~c"metadata.config" => metadata,
      ~c"contents.tar.gz" => contents
    } = Map.new(outer)

    unless Base.encode16(:crypto.hash(:sha256, ["3", metadata, contents])) == checksum,
      do: raise("invalid Hex archive checksum")

    members = files!(contents, [:compressed])
    names = Enum.map(members, fn {name, _} -> List.to_string(name) end)

    Enum.each(@required ++ ["lib/wotex/streams.ex"], fn path ->
      unless path in names, do: raise("archive is missing #{path}")
    end)

    if Enum.any?(names, fn path ->
         Path.type(path) == :absolute or ".." in Path.split(path) or
           Regex.match?(@forbidden, path)
       end) do
      raise "archive contains an unsafe or development-only member"
    end

    expected =
      @required ++ Path.wildcard("lib/**/*.ex") ++ Path.wildcard("priv/{schemas,vectors}/*")

    unless Enum.sort(expected) == Enum.sort(names), do: raise("unexpected archive inventory")

    for {name, bytes} <- members do
      unless File.read!(name) == bytes, do: raise("changed archive member")
    end

    members
  end

  defp files!(bytes, options) do
    archive = {:binary, bytes}

    with {:ok, entries} <- :erl_tar.table(archive, [:verbose | options]),
         true <- Enum.all?(entries, &(elem(&1, 1) == :regular)),
         {:ok, files} <- :erl_tar.extract(archive, [:memory | options]) do
      files
    else
      _ -> raise "invalid Hex archive"
    end
  end

  defp identities("rtp", extracted) do
    implementation =
      for path <- ~w(rtp.ex rtp/packet.ex rtp/receiver.ex) do
        File.read!(Path.join([extracted, "lib/wotex/streams", path]))
      end

    %{
      "implementation" => :sha256 |> :crypto.hash(implementation) |> Base.encode16(case: :lower),
      "sender" => digest("test/support/rtp_sender.json"),
      "schema" => digest(Path.join(extracted, "priv/schemas/rtp.json")),
      "vectors" => digest(Path.join(extracted, "priv/vectors/rtp.json"))
    }
  end

  defp identities("live_camera", extracted) do
    files =
      ~w(live_camera.ex live_camera/profile.ex live_camera/producer.ex live_camera/socket.ex
         live_camera/wire.ex live_camera/receiver.ex rtsp/message.ex rtp/packet.ex)

    implementation = Enum.map(files, &File.read!(Path.join([extracted, "lib/wotex/streams", &1])))

    %{
      "implementation" => sha256(implementation),
      "peer" => digest("test/support/live_camera.exs"),
      "schema" => digest(Path.join(extracted, "priv/schemas/live-camera.json")),
      "vectors" => digest(Path.join(extracted, "priv/vectors/live-camera.json"))
    }
  end

  defp identities("secure_camera", extracted) do
    files = ~w(secure_camera.ex live_camera/profile.ex secure_camera/route.ex secure_camera/tls.ex
               secure_camera/wire.ex secure_camera/presentation.ex secure_camera/media.ex
               live_camera.ex live_camera/producer.ex live_camera/socket.ex live_camera/wire.ex
               live_camera/receiver.ex)
    implementation = Enum.map(files, &File.read!(Path.join([extracted, "lib/wotex/streams", &1])))

    %{
      "implementation" => sha256(implementation),
      "peer" => digest("test/support/secure_camera.exs"),
      "client" => digest("test/support/secure_camera_client.exs"),
      "schema" => digest(Path.join(extracted, "priv/schemas/secure-camera.json")),
      "vectors" => digest(Path.join(extracted, "priv/vectors/secure-camera.json"))
    }
  end

  defp identities("rtsp", extracted) do
    implementation =
      for path <- ~w(rtsp.ex rtsp/message.ex rtsp/transcript.ex) do
        File.read!(Path.join([extracted, "lib/wotex/streams", path]))
      end

    %{
      "implementation" => :sha256 |> :crypto.hash(implementation) |> Base.encode16(case: :lower),
      "client" => digest("test/support/rtsp_client.json"),
      "schema" => digest(Path.join(extracted, "priv/schemas/rtsp.json")),
      "vectors" => digest(Path.join(extracted, "priv/vectors/rtsp.json"))
    }
  end

  defp identities("webrtc", extracted) do
    implementation =
      for path <- ~w(webrtc.ex webrtc/receiver.ex) do
        File.read!(Path.join([extracted, "lib/wotex/streams", path]))
      end

    %{
      "implementation" => :sha256 |> :crypto.hash(implementation) |> Base.encode16(case: :lower),
      "peer" => digest("test/support/webrtc_peer.json"),
      "session" => digest("test/support/webrtc_session.exs"),
      "schema" => digest(Path.join(extracted, "priv/schemas/webrtc.json")),
      "vectors" => digest(Path.join(extracted, "priv/vectors/webrtc.json"))
    }
  end

  defp identities("sendspin", extracted) do
    implementation =
      for path <- ~w(sendspin.ex sendspin/packet.ex sendspin/receiver.ex) do
        File.read!(Path.join([extracted, "lib/wotex/streams", path]))
      end

    %{
      "implementation" => :sha256 |> :crypto.hash(implementation) |> Base.encode16(case: :lower),
      "peer" => digest("test/support/sendspin_peer.json"),
      "session" => digest("test/support/sendspin_session.exs"),
      "schema" => digest(Path.join(extracted, "priv/schemas/sendspin.json")),
      "vectors" => digest(Path.join(extracted, "priv/vectors/sendspin.json"))
    }
  end

  defp identities("waveform", extracted) do
    %{
      "implementation" => digest("test/support/waveform_consumer.exs"),
      "vectors" => digest(Path.join(extracted, "priv/vectors/session.json"))
    }
  end

  defp write_consumer!(consumer, extracted, name) do
    File.mkdir_p!(Path.join(consumer, "test"))

    # Pin inspected inputs before compiling the consumer.
    pins = identities(name, extracted)
    File.write!(Path.join(consumer, "test/inputs.json"), JSON.encode!(pins))

    File.write!(Path.join(consumer, "mix.exs"), """
    defmodule WotexStreamsArchiveConsumer.MixProject do
      use Mix.Project
      def project do
        [app: :wotex_streams_archive_consumer, version: "0.0.0", elixir: "~> 1.18",
         deps: [{:wotex_streams, path: #{inspect(extracted)}}]]
      end
      def application, do: [extra_applications: []]
    end
    """)

    File.write!(Path.join(consumer, "test/test_helper.exs"), """
    ExUnit.start(seed: 0, max_cases: 1)
    ExUnit.after_suite(fn
      %{total: total, failures: 0, skipped: 0, excluded: 0} ->
        File.write!("suite-count", Integer.to_string(total))
      _ -> :ok
    end)
    """)

    if name == "rtp" do
      File.cp!("test/support/rtp_sender.json", Path.join(consumer, "test/rtp_sender.json"))
      IO.puts("offline sender sha256=#{pins["sender"]}")
    end

    if name == "live_camera" do
      File.mkdir!(Path.join(consumer, "support"))
      File.cp!("test/support/live_camera.exs", Path.join(consumer, "support/live_camera.exs"))
      IO.puts("loopback camera sha256=#{pins["peer"]}")
    end

    if name == "secure_camera" do
      File.mkdir!(Path.join(consumer, "support"))

      for input <- ~w(secure_camera.exs secure_camera_client.exs) do
        File.cp!("test/support/#{input}", Path.join(consumer, "support/#{input}"))
      end

      IO.puts("TLS camera peer sha256=#{pins["peer"]} client sha256=#{pins["client"]}")
    end

    if name == "rtsp" do
      File.cp!("test/support/rtsp_client.json", Path.join(consumer, "test/rtsp_client.json"))
      IO.puts("offline client sha256=#{pins["client"]}")
    end

    if name in ~w(webrtc sendspin) do
      File.mkdir!(Path.join(consumer, "support"))

      for input <- ["#{name}_peer.json", "#{name}_session.exs"] do
        File.cp!("test/support/#{input}", Path.join(consumer, "support/#{input}"))
      end

      label = if name == "webrtc", do: "data channel", else: "paired player"
      IO.puts("#{label} peer sha256=#{pins["peer"]}")
      IO.puts("#{label} session sha256=#{pins["session"]}")
    end

    File.cp!("test/support/#{name}_consumer.exs", Path.join(consumer, "test/#{name}_test.exs"))

    File.write!(Path.join(consumer, "test/consumer_test.exs"), """
    defmodule WotexStreamsArchiveConsumerTest do
      @moduledoc false

      use ExUnit.Case
      alias Wotex.Streams.{Control, Descriptor, Frame, Limits, Status}

      test "a passive archive consumer can validate the complete sample" do
        beam = Wotex.Streams |> :code.which() |> List.to_string() |> Path.expand()
        assert Path.dirname(beam) == Path.expand("_build/test/lib/wotex_streams/ebin")
        refute List.keymember?(Application.started_applications(), :wotex_streams, 0)
        refute Code.ensure_loaded?(ExCoveralls)
        assert Application.load(:wotex_streams) in [:ok, {:error, {:already_loaded, :wotex_streams}}]
        assert Application.spec(:wotex_streams, :mod) in [nil, [], :undefined]

        for module <- Application.spec(:wotex_streams, :modules) do
          assert {:module, ^module} = Code.ensure_loaded(module)
          assert Path.dirname(List.to_string(:code.which(module))) == Path.dirname(beam)
          source = List.to_string(module.module_info(:compile)[:source])
          assert String.starts_with?(source, Path.expand("../extracted/lib") <> "/")
        end

        path = Application.app_dir(:wotex_streams, "priv/vectors/session.json")
        v = JSON.decode!(File.read!(path))
        assert {:ok, limits} = Limits.new(v["limits"])
        assert {:ok, description} = Descriptor.new(v["descriptor"], limits)
        frame = Map.put(v["frame"], "payload", Base.decode16!(v["payload_hex"]))
        assert {:ok, ^frame} = Frame.new(frame, description, limits)
        assert {:ok, _} = Status.new(v["status"], description, limits)
        assert {:ok, _} = Control.new(v["control"], limits)
        assert {:error, _} = Frame.new(Map.put(frame, "payload", nil), description, limits)
      end
    end
    """)
  end

  defp run!(command, arguments, directory, environment) do
    {_output, status} =
      System.cmd(command, arguments,
        cd: directory,
        env: environment,
        into: IO.stream(),
        stderr_to_stdout: true
      )

    unless status == 0, do: raise("#{command} #{Enum.join(arguments, " ")} failed")
  end

  defp release_env do
    scrub =
      ~w(WOTEX_PATH_DEPS MIX_PATH ERL_LIBS MIX_BUILD_PATH MIX_BUILD_ROOT MIX_DEPS_PATH MIX_EXS MIX_TARGET)

    [{"MIX_ENV", "test"}, {"HEX_OFFLINE", "1"} | Enum.map(scrub, &{&1, nil})]
  end

  defp digest(path) do
    path |> File.read!() |> sha256()
  end

  defp sha256(bytes) do
    :sha256 |> :crypto.hash(bytes) |> Base.encode16(case: :lower)
  end
end

Wotex.Streams.Check.Archive.main()
