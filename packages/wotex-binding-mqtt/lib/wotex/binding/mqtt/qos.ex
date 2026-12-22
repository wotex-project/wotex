defmodule Wotex.Binding.MQTT.QoS do
  @moduledoc """
  Reads the Quality of Service of a Form: 0, 1 or 2, as a number or a text.

  | Level | A message arrives |
  | --- | --- |
  | 0 | At most once |
  | 1 | At least once |
  | 2 | Once |

  This is between client and broker. It does not say whether a device received the message.

  ## Examples

      iex> Wotex.Binding.MQTT.QoS.normalize("1")
      {:ok, 1}

      iex> Wotex.Binding.MQTT.QoS.normalize(2)
      {:ok, 2}
  """

  alias Wotex.Binding.MQTT.Error

  @type t :: 0 | 1 | 2

  @doc "Normalizes an integer or string QoS level from zero through two."
  @spec normalize(term()) :: {:ok, t()} | {:error, Error.t()}
  def normalize(value) when value in [0, 1, 2], do: {:ok, value}
  def normalize("0"), do: {:ok, 0}
  def normalize("1"), do: {:ok, 1}
  def normalize("2"), do: {:ok, 2}

  def normalize(_) do
    {:error,
     Error.new(
       :invalid_qos,
       :command,
       :protocol,
       "mqv:qos must be an integer or string from zero through two"
     )}
  end
end
