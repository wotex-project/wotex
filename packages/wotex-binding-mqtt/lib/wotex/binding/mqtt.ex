defmodule Wotex.Binding.MQTT do
  @moduledoc """
  Maps Things to MQTT, using the MQTT client your application already has.

    * `Wotex.Binding.MQTT.Client` is the adapter you write around your client
    * `Wotex.Binding.MQTT.TransportConfig` configures it
    * `Wotex.Binding.MQTT.Transport` is what you give to Wotex Runtime
    * `Wotex.Binding.MQTT.JSONProjection` reads single fields without rounding

  `profile/0` tells Runtime which Forms this package can use: `mqtt` and `mqtts`
  addresses with JSON content. Your application owns the connection and decides who
  may use it. Loading the package starts nothing.

  The mapping follows a dated W3C draft, so it is not a conformance claim. The README
  shows a complete adapter.
  """

  alias Wotex.Runtime.BindingProfile

  @operations [
    :readproperty,
    :writeproperty,
    :observeproperty,
    :unobserveproperty,
    :invokeaction,
    :subscribeevent,
    :unsubscribeevent
  ]

  @doc "Returns the Runtime binding profile for JSON over MQTT."
  @spec profile() :: BindingProfile.t()
  def profile do
    {:ok, profile} =
      BindingProfile.new(
        id: :mqtt,
        schemes: ["mqtt", "mqtts"],
        operations: @operations,
        media_types: ["application/json"]
      )

    profile
  end
end
