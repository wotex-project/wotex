defmodule Wotex.Zigbee.ZCL.Configuration.Request do
  @moduledoc """
  A request to write attributes or set up reporting.

  Make it with `Wotex.Zigbee.ZCL.Configuration` and send its `payload` in a `Wotex.Zigbee.DataRequest`. Keep the complete value:
  you need it to read the answer.
  """

  @enforce_keys [:command, :sequence, :direction, :manufacturer, :records, :payload]
  defstruct @enforce_keys

  @type t :: %__MODULE__{
          command: :write_attributes | :configure_reporting | :read_reporting,
          sequence: byte(),
          direction: Wotex.Zigbee.ZCL.direction(),
          manufacturer: 0..0xFFFF | nil,
          records: [map()],
          payload: binary()
        }
end
