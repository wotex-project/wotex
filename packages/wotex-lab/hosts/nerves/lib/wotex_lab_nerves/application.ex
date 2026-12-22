defmodule WotexLabNerves.Application do
  @moduledoc """
  Starts the Lab on the Raspberry Pi 4.

  Nothing else starts: no experiment, network client or Thing. To test the device, call
  `WotexLabNerves.Smoke.run/0` yourself.
  """

  use Application

  @impl Application
  def start(_, _) do
    children = [
      Wotex.Lab.child_spec(
        id: "nerves-rpi4",
        name: WotexLabNerves.Lab,
        max_children: 8
      )
    ]

    Supervisor.start_link(children, strategy: :one_for_one, name: WotexLabNerves.Supervisor)
  end
end
