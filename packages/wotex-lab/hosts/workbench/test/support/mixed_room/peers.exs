defmodule WotexLabWorkbench.Test.MixedPeers do
  @moduledoc false

  alias Wotex.Lab.Test.{HttpServer, MqttBroker}

  @doc false
  @spec start(map()) :: map()
  def start(peer) do
    wire = File.read!(Path.join(__DIR__, "wire.json")) |> Jason.decode!()
    {:ok, http} = HttpServer.start(self())
    password = Base.url_encode64(:crypto.strong_rand_bytes(16))
    user = "meter"
    broker = MqttBroker.start(credentials: {user, password}, acl: %{user => [wire["topic"]]})

    profile = %{
      id: "zone",
      title: "Zone",
      http_port: http.port,
      mqtt_port: broker.port,
      modbus_port: peer.port,
      unit_id: 1
    }

    options = [
      mixed_rooms: [profile],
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
