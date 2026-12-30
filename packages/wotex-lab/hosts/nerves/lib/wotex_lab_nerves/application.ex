defmodule WotexLabNerves.Application do
  @moduledoc """
  Starts one Lab for the selected Nerves system or the local host.

  Nothing else starts: no experiment, network client or Thing. To test the device, call
  `WotexLabNerves.Smoke.run/0` yourself.
  """

  use Application

  @id "nerves-" <> String.replace(Atom.to_string(Mix.target()), "_", "-")

  @impl Application
  def start(_, _) do
    children = [
      Wotex.Lab.child_spec(
        id: @id,
        name: WotexLabNerves.Lab,
        max_children: 8
      )
    ]

    Supervisor.start_link(children, strategy: :one_for_one, name: WotexLabNerves.Supervisor)
  end
end
