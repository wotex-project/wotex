defmodule Wotex.Lab.Test.MqttBroker do
  @moduledoc false

  # A disposable eclipse-mosquitto:2 container for the MQTT lane. Each broker
  # binds an ephemeral loopback port, keeps no persistence, and is removed in
  # `on_exit`. Every run also gets its own topic prefix so concurrent tests and
  # repeated runs never share retained state.
  #
  # Readiness is an MQTT CONNACK, not an accepted TCP connection: the Docker
  # port proxy accepts connections before the broker listens inside the
  # container and then closes them. A fixture client linked to a test process
  # that connects in that window exits with `{:shutdown, :closed}` and takes the
  # test process with it.

  alias Wotex.Lab.Test.ChildEnvironment

  @image "eclipse-mosquitto:2@sha256:fa12172a051310efe5bcb7a6a11b77bd5faacb82cbacd7742aa758bf024fd8e4"
  @loopback ~c"127.0.0.1"

  @type t :: %{
          required(:host) => String.t(),
          required(:port) => pos_integer(),
          required(:container) => String.t(),
          required(:prefix) => String.t(),
          required(:scheme) => :mqtt | :mqtts,
          optional(:ca_certfile) => String.t()
        }

  @spec start(keyword()) :: t()
  def start(opts \\ []) do
    fixture = configure(opts)
    container = run(fixture.directory, fixture.listener)

    ExUnit.Callbacks.on_exit(fn ->
      halt(container)
      File.rm_rf(fixture.directory)
    end)

    port = mapped_port(container, fixture.listener, 40)
    :ok = await_broker(fixture, port, System.monotonic_time(:millisecond) + 20_000)

    %{
      host: fixture.host,
      port: port,
      container: container,
      prefix: "lab/" <> token(),
      scheme: fixture.scheme,
      ca_certfile: fixture.ca_certfile
    }
  end

  @spec halt(String.t()) :: :ok
  def halt(container) do
    _ =
      System.cmd("docker", ["rm", "--force", "--volumes", container],
        env: ChildEnvironment.scrubbed(),
        stderr_to_stdout: true
      )

    :ok
  end

  @spec stop(String.t()) :: :ok
  def stop(container) do
    _ =
      System.cmd("docker", ["stop", "--time", "2", container],
        env: ChildEnvironment.scrubbed(),
        stderr_to_stdout: true
      )

    :ok
  end

  @spec href(t()) :: String.t()
  def href(broker), do: "#{broker.scheme}://#{broker.host}:#{broker.port}"

  @spec publish(t(), String.t(), binary(), keyword()) :: :ok
  def publish(broker, topic, payload, opts \\ []) do
    {:ok, client} =
      :emqtt.start_link(fixture_options(broker) ++ Keyword.take(opts, [:username, :password]))

    {:ok, _} = :emqtt.connect(client)

    {:ok, _} =
      :emqtt.publish(client, topic, %{}, payload,
        qos: 1,
        retain: Keyword.get(opts, :retain, false)
      )

    :ok = :emqtt.disconnect(client)
    :ok
  end

  @spec listen(t(), String.t(), keyword()) :: pid()
  def listen(broker, filter, opts \\ []) do
    credentials = Keyword.take(opts, [:username, :password])
    {:ok, client} = :emqtt.start_link(fixture_options(broker) ++ credentials)
    {:ok, _} = :emqtt.connect(client)
    {:ok, _, _} = :emqtt.subscribe(client, %{}, [{filter, [qos: 1]}])
    client
  end

  @spec fixture_options(t()) :: keyword()
  def fixture_options(broker) do
    base = [
      host: @loopback,
      port: broker.port,
      clientid: "lab-fixture-" <> token(),
      proto_ver: :v5,
      clean_start: true,
      reconnect: false,
      connect_timeout: 5
    ]

    base ++ tls_options(broker)
  end

  @spec token() :: String.t()
  def token, do: Base.url_encode64(:crypto.strong_rand_bytes(6), padding: false)

  defp configure(opts) do
    root = System.get_env("WOTEX_LAB_REFERENCE_SERVICES") || System.tmp_dir!()
    directory = Path.join(root, "wotex-lab-mqtt-" <> token())
    File.mkdir!(directory)
    File.chmod!(directory, 0o755)

    certs = certificates(Keyword.get(opts, :tls, false))
    tls? = not is_nil(certs)
    listener = if tls?, do: 8_883, else: 1_883

    lines =
      ["listener #{listener}", "persistence false", "sys_interval 1"] ++
        authentication(directory, opts) ++ acl(directory, opts) ++ tls(directory, certs)

    configuration = Path.join(directory, "mosquitto.conf")
    File.write!(configuration, Enum.join(lines, "\n") <> "\n")
    File.chmod!(configuration, 0o644)

    %{
      directory: directory,
      listener: listener,
      scheme: if(tls?, do: :mqtts, else: :mqtt),
      host: if(tls?, do: certs.host, else: "127.0.0.1"),
      ca_certfile: if(tls?, do: certs.ca_certfile, else: nil)
    }
  end

  defp authentication(directory, opts) do
    case normalize_credentials(Keyword.get(opts, :credentials)) do
      [] ->
        ["allow_anonymous true"]

      credentials ->
        credentials
        |> Enum.with_index()
        |> Enum.each(&add_credential(directory, &1))

        File.chmod!(Path.join(directory, "passwd"), 0o644)
        ["allow_anonymous false", "password_file /mosquitto/config/passwd"]
    end
  end

  defp add_credential(directory, {{user, password}, index}) do
    create = if index == 0, do: ["-c"], else: []

    {_, 0} =
      System.cmd(
        "docker",
        ChildEnvironment.docker_run() ++
          ["--rm", "--volume", directory <> ":/work", @image] ++
          ["mosquitto_passwd", "-b"] ++ create ++ ["/work/passwd", user, password],
        env: ChildEnvironment.scrubbed(),
        stderr_to_stdout: true
      )
  end

  defp normalize_credentials(nil), do: []
  defp normalize_credentials({user, password}), do: [{user, password}]
  defp normalize_credentials(credentials) when is_list(credentials), do: credentials

  defp acl(directory, opts) do
    case Keyword.get(opts, :acl) do
      nil ->
        []

      rules when is_map(rules) ->
        contents =
          Enum.flat_map(rules, fn {user, topics} ->
            ["user #{user}" | Enum.map(topics, &"topic readwrite #{&1}")]
          end)
          |> Enum.join("\n")

        path = Path.join(directory, "acl")
        File.write!(path, contents <> "\n")
        File.chmod!(path, 0o644)
        ["acl_file /mosquitto/config/acl"]
    end
  end

  defp certificates(false), do: nil
  defp certificates(%{} = certs), do: certs

  defp certificates(true) do
    %{
      host: "localhost",
      ca_certfile: tls_fixture("ca-cert.pem"),
      certfile: tls_fixture("localhost-cert.pem"),
      keyfile: tls_fixture("localhost-key.pem")
    }
  end

  defp tls(_, nil), do: []

  defp tls(directory, certs) do
    for {filename, source} <- [
          {"ca-cert.pem", certs.ca_certfile},
          {"localhost-cert.pem", certs.certfile},
          {"localhost-key.pem", certs.keyfile}
        ] do
      File.cp!(source, Path.join(directory, filename))
      File.chmod!(Path.join(directory, filename), 0o644)
    end

    [
      "cafile /mosquitto/config/ca-cert.pem",
      "certfile /mosquitto/config/localhost-cert.pem",
      "keyfile /mosquitto/config/localhost-key.pem",
      "tls_version tlsv1.2"
    ]
  end

  defp tls_fixture(filename),
    do: Path.expand(Path.join([__DIR__, "../fixtures/tls", filename]))

  defp tls_options(%{scheme: :mqtt}), do: []

  defp tls_options(%{scheme: :mqtts} = broker) do
    [
      ssl: true,
      ssl_opts: [
        verify: :verify_peer,
        cacertfile: String.to_charlist(broker.ca_certfile),
        server_name_indication: String.to_charlist(broker.host),
        customize_hostname_check: [match_fun: :public_key.pkix_verify_hostname_match_fun(:https)]
      ]
    ]
  end

  defp run(directory, listener) do
    {output, 0} =
      System.cmd(
        "docker",
        ChildEnvironment.docker_run() ++
          ["--detach", "--rm", "--publish", "127.0.0.1::#{listener}"] ++
          ["--volume", directory <> ":/mosquitto/config:ro", @image],
        env: ChildEnvironment.scrubbed(),
        stderr_to_stdout: true
      )

    # The first run also downloads the image. The ID is the last line.
    List.last(String.split(output, "\n", trim: true))
  end

  defp mapped_port(container, _, 0),
    do: raise("broker #{container} published no mapped port")

  defp mapped_port(container, listener, attempts) do
    case System.cmd("docker", ["port", container, Integer.to_string(listener)],
           env: ChildEnvironment.scrubbed(),
           stderr_to_stdout: true
         ) do
      {output, 0} ->
        case String.split(String.trim(output), "\n", trim: true) do
          [] ->
            retry_port(container, listener, attempts)

          [mapping | _] ->
            mapping
            |> String.split(":")
            |> List.last()
            |> String.to_integer()
        end

      {_, _} ->
        retry_port(container, listener, attempts)
    end
  end

  defp retry_port(container, listener, attempts) do
    Process.sleep(50)
    mapped_port(container, listener, attempts - 1)
  end

  # Any CONNACK, including a refusal for missing credentials, proves the broker
  # serves MQTT on the mapped port.
  defp await_broker(fixture, port, deadline) do
    cond do
      connack?(fixture, port) ->
        :ok

      System.monotonic_time(:millisecond) >= deadline ->
        raise "broker on port #{port} never answered an MQTT CONNECT"

      true ->
        Process.sleep(50)
        await_broker(fixture, port, deadline)
    end
  end

  defp connack?(fixture, port) do
    client_id = "lab-ready-" <> token()

    connect =
      <<0x10, 12 + byte_size(client_id), 0, 4, "MQTT", 4, 2, 0, 5, byte_size(client_id)::16,
        client_id::binary>>

    case probe_open(fixture, port) do
      {:ok, {transport, socket}} ->
        try do
          with :ok <- transport.send(socket, connect),
               {:ok, <<0x20, _::binary>>} <- transport.recv(socket, 0, 500) do
            true
          else
            _ -> false
          end
        after
          transport.close(socket)
        end

      _ ->
        false
    end
  end

  defp probe_open(%{scheme: :mqtt}, port) do
    with {:ok, socket} <- :gen_tcp.connect(@loopback, port, [:binary, active: false], 500),
         do: {:ok, {:gen_tcp, socket}}
  end

  defp probe_open(%{scheme: :mqtts} = fixture, port) do
    options =
      [:binary, active: false] ++
        Keyword.fetch!(tls_options(fixture), :ssl_opts)

    with {:ok, socket} <- :ssl.connect(@loopback, port, options, 500),
         do: {:ok, {:ssl, socket}}
  end
end
