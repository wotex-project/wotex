defmodule Wotex.Lab.RehearsalSimulatorTest do
  @moduledoc false

  @behaviour Plug

  use ExUnit.Case, async: false

  import Wotex.Lab.Test.RehearsalFixture

  alias Wotex.Lab.Rehearsal
  alias Wotex.Lab.Test.{ModbusSimulator, MqttBroker}
  alias Wotex.Modbus

  @moduletag :rehearsal_peers
  @moduletag capture_log: true
  @moduletag timeout: 180_000
  @topic "rehearsal/illuminance"
  @register 8

  setup_all do
    %{image: ModbusSimulator.prepare()}
  end

  test "separate HTTP and MQTT sources lead to one simulated write and independent read", %{
    image: image
  } do
    url = motion_peer()
    peer = ModbusSimulator.start(image)
    reader = ModbusSimulator.connect(peer)
    writer = ModbusSimulator.connect(peer)
    layout = put_in(plan(), [:channels, "lux", :source], "meter")

    baseline = movement(url)
    lux = illuminance()
    initial = read_level(reader)
    motion = movement(url)
    assert {baseline, lux, initial, motion} == {false, 19_999, 0, true}
    packet = sample("lux", lux)

    inputs = [
      sample("edge", baseline),
      packet,
      packet,
      sample("level", initial),
      sample("edge", motion, 2)
    ]

    assert {:ok, %{pending: %{stage: :review, ticket: ticket, desired: 65}}} =
             Rehearsal.play(layout, inputs)

    assert {:ok, %{pending: nil}} = Rehearsal.play(layout, followed_by(inputs, {:cancel, ticket}))
    assert read_level(reader) == initial

    # The test operator explicitly drives the disposable peer. Replaying a
    # decision cannot touch the socket, even when the response was lost.
    assert :ok = Modbus.write_holding_register(writer, @register, 65)
    decision = inputs ++ [{:approve, ticket, :unknown}, {:approve, ticket, :accepted}]
    assert {:ok, %{pending: %{stage: :unknown}}} = Rehearsal.play(layout, decision)
    level = read_level(reader)
    assert level == 65

    assert {:ok, %{pending: nil, trace: trace}} =
             Rehearsal.play(layout, decision ++ [{:advance, 1}, sample("level", level, 2, 1)])

    assert Enum.map(Enum.take(trace, -4), & &1.outcome) == [:unknown, :ignored, :advanced, :matched]
    assert Enum.count(trace, &(&1.outcome == :review)) == 1
  end

  defp read_level(reader) do
    assert {:ok, [value]} = Modbus.read_holding_registers(reader, @register, 1)
    value
  end

  defp illuminance do
    user = "reader"
    password = MqttBroker.token()
    options = [username: user, password: password]
    broker = MqttBroker.start(credentials: {user, password}, acl: %{user => [@topic]})
    client = MqttBroker.listen(broker, @topic, options)

    try do
      :ok = MqttBroker.publish(broker, @topic, "19999", options)
      assert_receive {:publish, %{topic: @topic, payload: payload, qos: 1}}, 5_000
      String.to_integer(payload)
    after
      :emqtt.disconnect(client)
    end
  end

  defp motion_peer do
    readings = start_supervised!({Agent, fn -> [false, true] end})

    server =
      start_supervised!(
        {Bandit, plug: {__MODULE__, readings}, ip: {127, 0, 0, 1}, port: 0, startup_log: false}
      )

    {:ok, {_, port}} = ThousandIsland.listener_info(server)
    "http://127.0.0.1:#{port}/movement"
  end

  defp movement(url) do
    %{status: 200, body: %{"movement" => movement}} =
      Req.get!(url, retry: false, redirect: false, receive_timeout: 2_000)

    movement
  end

  @impl Plug
  def init(readings), do: readings

  @impl Plug
  def call(%{method: "GET", request_path: "/movement"} = conn, readings) do
    motion = Agent.get_and_update(readings, fn [value | rest] -> {value, rest} end)

    conn
    |> Plug.Conn.put_resp_content_type("application/json")
    |> Plug.Conn.send_resp(200, JSON.encode!(%{movement: motion}))
  end

  def call(conn, _), do: Plug.Conn.send_resp(conn, 404, "")
end
