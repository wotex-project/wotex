Code.require_file("../../test/support/secure_camera.exs", __DIR__)

defmodule Wotex.Streams.Check.CameraContainers do
  @moduledoc false

  alias Wotex.Streams.SecureCameraPeer, as: Peer

  @server "bluenviron/mediamtx@sha256:5eaaa67d61e2202458684c8b7da2c4f91f9536970a69db37858b3044a8b016d0"
  @runtime "elixir@sha256:ab1405bf5e3d6402d2bb76e60ebb923118f00538fcb3570320d0743f3bc4ec90"
  @options ~w(--pull=never --read-only --cap-drop=ALL --security-opt=no-new-privileges
              --pids-limit=128 --memory=256m --cpus=1 --user=65534:65534)
  @publisher ~w(ffmpeg -hide_banner -loglevel error -nostdin -re -f lavfi -i testsrc2=size=320x184:rate=5
                -t 25 -an -c:v libx264 -preset ultrafast -tune zerolatency -x264-params repeat-headers=0:keyint=10
                -bf 0 -f rtsp -pkt_size 1200 -rtsp_transport tcp rtsp://127.0.0.1:8554/synthetic)

  @doc "Runs only on request, with no external network, port publishing or socket mounts."
  @spec run!(Path.t(), Path.t(), map()) :: :ok
  def run!(consumer, extracted, pins) do
    root = Path.join(consumer, "fixtures")
    File.mkdir!(root)
    File.chmod!(root, 0o700)
    label = "wotex.camera=" <> Base.encode16(:crypto.strong_rand_bytes(16), case: :lower)

    try do
      prepare!(root, consumer, extracted)
      result = check!(root, label)
      true = result["implementation"] == pins["implementation"]
      true = result["vectors"] == pins["vectors"]
      IO.puts("Independent camera " <> JSON.encode!(result))
    after
      try do
        cleanup!(label)
      after
        File.rm_rf!(root)
      end
    end

    IO.puts("Remaining camera containers and fixture directories: 0")
  end

  defp prepare!(root, consumer, extracted) do
    server = Path.join(root, "server")
    client = Path.join(root, "client")
    File.mkdir!(server)
    File.mkdir_p!(Path.join(client, "wotex_streams"))
    identity = Peer.identity()
    password = "p" <> Base.url_encode64(:crypto.strong_rand_bytes(24), padding: false)
    pem!(server, "key", identity.key)
    pem!(server, "cert", {:Certificate, identity.cert})
    File.write!(Path.join(server, "server.yml"), configuration(password))

    digest = Base.encode16(:crypto.hash(:sha256, identity.cert), case: :lower)
    File.write!(Path.join(client, "ca.der"), identity.ca)
    File.write!(Path.join(client, "leaf.sha256"), digest)
    File.write!(Path.join(client, "password"), password)
    File.cp!(Path.join(__DIR__, "camera_consumer.exs"), Path.join(client, "camera_consumer.exs"))
    File.cp!("test/support/secure_camera_client.exs", Path.join(client, "secure_camera_client.exs"))

    File.cp_r!(
      Path.join(consumer, "_build/test/lib/wotex_streams/ebin"),
      Path.join(client, "wotex_streams/ebin")
    )

    File.cp_r!(Path.join(extracted, "priv"), Path.join(client, "wotex_streams/priv"))

    # Both processes have an unprivileged UID. Only the corresponding
    # subdirectory of the mode-0700 parent is mounted in each container.
    for path <- Path.wildcard(Path.join(root, "**/*")) do
      File.chmod!(path, if(File.dir?(path), do: 0o755, else: 0o644))
    end
  end

  defp pem!(directory, name, {type, der}) do
    bytes = :public_key.pem_encode([{type, der, :not_encrypted}])
    File.write!(Path.join(directory, name <> ".pem"), bytes)
  end

  defp configuration(password) do
    """
    logLevel: info
    rtspAddress: 127.0.0.1:8554
    rtspsAddress: 127.0.0.1:8322
    rtspTransports: [tcp]
    rtspEncryption: optional
    rtspServerKey: /fixtures/key.pem
    rtspServerCert: /fixtures/cert.pem
    rtspAuthMethods: [basic]
    moq: false
    rtmp: false
    srt: false
    hls: false
    webrtc: false
    playback: false
    authInternalUsers:
    - user: any
      ips: [127.0.0.1]
      permissions:
      - action: publish
        path: synthetic
    - user: watch
      pass: #{password}
      ips: [127.0.0.1]
      permissions:
      - action: read
        path: synthetic
    paths:
      synthetic:
    """
  end

  defp check!(root, label) do
    server =
      docker!(
        ["run", "-d", "--label", label, "--network=none" | @options] ++
          [
            "-v",
            root <> "/server:/fixtures:ro",
            "--entrypoint",
            "timeout",
            @server,
            "45",
            "/mediamtx",
            "/fixtures/server.yml"
          ]
      )

    true = Regex.match?(~r/\A[0-9a-f]{64}\z/, server)
    wait_for!(server, "[RTSPS] started", 30)
    docker!(["exec", "-d", server | @publisher])
    wait_for!(server, "is publishing to path 'synthetic'", 40)

    output =
      docker!(
        ["run", "--label", label, "--network=container:" <> server | @options] ++
          [
            "-v",
            root <> "/client:/client:ro",
            "-w",
            "/client",
            "-e",
            "HOME=/tmp",
            "-e",
            "ERL_CRASH_DUMP=/dev/null",
            "-e",
            "ERL_FLAGS=+S 2:2",
            "--tmpfs",
            "/tmp:rw,noexec,nosuid,nodev,size=32m",
            @runtime,
            "timeout",
            "25",
            "elixir",
            "-pa",
            "wotex_streams/ebin",
            "camera_consumer.exs"
          ]
      )

    logs = docker!(["logs", "--tail", "64", server])
    true = String.contains?(logs, "authentication failed")
    3 = length(Regex.scan(~r/\[RTSPS\] \[conn [^\]]+\] opened/, logs))
    1 = length(:binary.matches(logs, "is reading"))
    1 = length(:binary.matches(logs, "destroyed: torn down by"))
    JSON.decode!(output) |> Map.put("teardowns", 1)
  end

  defp wait_for!(_, _, 0), do: raise("camera startup timeout")

  defp wait_for!(id, expected, attempts) do
    unless docker!(["logs", "--tail", "64", id]) =~ expected do
      Process.sleep(100)
      wait_for!(id, expected, attempts - 1)
    end
  end

  defp cleanup!(label) do
    args = ["ps", "-aq", "--no-trunc", "--filter", "label=" <> label]
    ids = String.split(docker!(args))
    if ids != [], do: docker!(["rm", "-f" | ids])
    "" = docker!(args)
  end

  defp docker!([operation | _] = args) do
    case System.cmd("docker", args, stderr_to_stdout: true) do
      {output, 0} ->
        String.trim(output)

      {raw, status} ->
        # Report only fixed, safe failure categories. Container stderr
        # can include private terms and must never reach the host log.
        stage = Regex.run(~r/camera_consumer\.exs:\d+/, raw) || ["fixture"]
        IO.puts("Camera failure in #{hd(stage)}")
        raise "camera docker #{operation} exited with #{status}"
    end
  end
end
