defmodule WotexLabWorkbenchWeb.E2E.MixedRoomsTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias Wotex.Lab.Test.{HttpServer, ModbusSimulator}
  alias Wotex.Runtime.{ConsumedThing, Context}
  alias WotexLabWorkbench.{Room, Sessions}
  alias WotexLabWorkbench.Test.{MixedPeers, ModbusRoom}
  alias WotexLabWorkbenchWeb.{Endpoint, Plugs.SessionToken}

  @moduletag e2e: true, mixed_room: true, timeout: 180_000

  setup_all do
    %{image: ModbusSimulator.prepare()}
  end

  for {lane, tls?} <- [loopback: false, routed: true] do
    @tag tls: tls?
    test "#{lane} peers support inspection, observation, one approval and independent verification",
         context do
      exercise(context)
    end
  end

  defp exercise(%{conn: conn, image: image, tls: tls?}) do
    peer = ModbusSimulator.start(image)
    peers = MixedPeers.start(peer, tls?)
    :ok = ModbusRoom.configure_options(peers.options)
    {:ok, session} = Sessions.open()
    reader = ModbusSimulator.consumed(peer)

    conn =
      conn
      |> add_session_cookie(
        [value: %{SessionToken.key() => session.token}],
        Endpoint.session_options()
      )
      |> visit("/")
      |> click_button("Board menu")
      |> click_button("Start Zone")
      |> assert_has("#wl-room-status", text: "Room started.")
      |> click_button("Actions for Thermostat")
      |> click("[role='menuitem']", "Inspect")
      |> click_button("Observe")
      |> assert_has(".wl-mixed-history", text: "Fresh")

    assert_receive {:stream_opened, []}, 2_000
    HttpServer.push(peers.http.controller, "data: 23\n\n")

    conn =
      conn
      |> assert_has(".wl-inspector-reading", text: "23°C")
      |> click_button("button", "Stop", exact: true)
      |> press("button[aria-label='Close inspector']", "Enter")
      |> click_button("Actions for Energy meter")
      |> click("[role='menuitem']", "Inspect")
      |> click_button("Observe")
      |> assert_has(".wl-inspector-reading", text: "420")

    MixedPeers.publish(peers, 2)

    conn =
      conn
      |> assert_has(".wl-mixed-history", text: "Gap")
      |> click_button("button", "Stop", exact: true)
      |> visit("/experiments?experiment=smart_room")
      |> click_button("#run-smart_room", "Run experiment", exact: true)
      |> assert_path("/runs/run-1")
      |> click_link("Review Action")
      |> assert_has("#approve-run-1")

    assert {:ok, %{payload: 21.0}} = read_target(reader)

    conn =
      conn
      |> click_button("Approve Action")
      |> refute_has("#approve-run-1")

    assert {:ok, %{payload: 22.5}} = read_target(reader)
    {:ok, %{room: room}} = Sessions.verify(session.token)
    assert [%{status: :dispatched, effect: 22.5}] = Room.runs(room)
    before = Room.things(room)

    conn
    |> visit("/runs/run-1?view=details")
    |> assert_has(".wl-meta-list dd", text: "Write acknowledged")
    |> assert_has(".wl-meta-list dd", text: "22.5 Cel", exact: true)
    |> refute_has(".wl-meta-list", text: "127.0.0.1")
    |> refute_has(".wl-meta-list", text: ".pem")
    |> visit("/runs/run-1?view=review")
    |> refute_has("#approve-run-1")

    assert before == Room.things(room)
    assert {:ok, _} = Sessions.end_room(session.token, room)
  end

  defp read_target(reader),
    do: ConsumedThing.read_property(reader, "target", Context.new!(request_id: "independent"))
end
