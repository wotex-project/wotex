defmodule WotexLabWorkbench.Test.MixedPeers do
  @moduledoc false

  alias Wotex.Lab.Test.{HttpServer, MqttBroker}

  @doc false
  @spec start(map(), boolean() | :wrong_name) :: map()
  def start(peer, tls? \\ false) do
    wire = File.read!(Path.join(__DIR__, "wire.json")) |> Jason.decode!()
    sensor = if tls?, do: identity(tls?)
    meter = if tls?, do: identity(tls?), else: false

    http_opts =
      if tls?, do: [scheme: :https, certfile: sensor.certfile, keyfile: sensor.keyfile], else: []

    {:ok, http} = HttpServer.start(self(), http_opts)
    password = Base.url_encode64(:crypto.strong_rand_bytes(16))
    user = "meter"

    broker =
      MqttBroker.start(credentials: {user, password}, acl: %{user => [wire["topic"]]}, tls: meter)

    {option, profile} =
      if tls? do
        ip = {127, 0, 0, 1}

        {:routed_rooms,
         %{
           id: "zone",
           title: "Zone",
           unit_id: 1,
           thermostat: {:https, ip, http.port, sensor.ca_certfile},
           meter: {:mqtts, ip, broker.port, meter.ca_certfile},
           actuator: {:isolated_tcp, ip, peer.port}
         }}
      else
        {:mixed_rooms,
         %{
           id: "zone",
           title: "Zone",
           http_port: http.port,
           mqtt_port: broker.port,
           modbus_port: peer.port,
           unit_id: 1
         }}
      end

    options = [
      {option, [profile]},
      mixed_credentials: fn "zone" -> {:ok, {:password, user, password}} end
    ]

    peers = %{
      wire: wire,
      options: options,
      profile: profile,
      http: http,
      broker: broker,
      credentials: [username: user, password: password, retain: true]
    }

    publish(peers, 0)
    peers
  end

  # Certificate files are private to this example. Issue an IP SAN instead
  # of relying on the test machine's name resolver or system trust store.
  defp identity(mode) do
    dir = Path.join(System.tmp_dir!(), "mixed-" <> MqttBroker.token())
    File.mkdir!(dir)
    File.chmod!(dir, 0o700)
    ExUnit.Callbacks.on_exit(fn -> File.rm_rf!(dir) end)
    opts = [digest: :sha256, key: {:namedCurve, :secp256r1}]

    {host, names} =
      case mode do
        true -> {"127.0.0.1", [iPAddress: <<127, 0, 0, 1>>]}
        :wrong_name -> {"localhost", [dNSName: ~c"localhost"]}
      end

    extension = {:Extension, {2, 5, 29, 17}, false, names}
    root = :public_key.pkix_test_root_cert(~c"Room CA", opts)
    peer = Keyword.put(opts, :extensions, [extension])
    data = :public_key.pkix_test_data(%{root: root, intermediates: [], peer: peer})

    %{
      host: host,
      ca_certfile: pem(dir, "root", {:Certificate, root.cert}),
      certfile: pem(dir, "peer", {:Certificate, data[:cert]}),
      keyfile: pem(dir, "key", data[:key])
    }
  end

  defp pem(dir, name, {type, der}) do
    path = Path.join(dir, name <> ".pem")
    File.write!(path, :public_key.pem_encode([{type, der, :not_encrypted}]))
    path
  end

  @doc false
  @spec publish(map(), non_neg_integer()) :: :ok
  def publish(peers, index) do
    payload =
      peers.wire["power"]
      |> Enum.at(index)
      |> Map.merge(%{
        "observed_at" => System.system_time(:millisecond),
        "boot_id" => peers.wire["boot_id"]
      })

    MqttBroker.publish(peers.broker, peers.wire["topic"], Jason.encode!(payload), peers.credentials)
  end
end
