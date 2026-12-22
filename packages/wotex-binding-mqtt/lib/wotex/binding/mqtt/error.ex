defmodule Wotex.Binding.MQTT.Error do
  @moduledoc """
  An error from this package.

  Use `code`, `phase` and `class` in your code. The text can change in a new version. Errors of your MQTT
  client are not copied, because they can contain a password.

  | `class` | Cause |
  | --- | --- |
  | `:timeout` | No answer in time |
  | `:unavailable` | Your client returned an error or crashed |
  | `:protocol` | A wrong message, Form or value |
  | `:permanent` | A wrong setting. Trying again does not help |

  The first two may pass. That does not make it safe to repeat an Action.
  """

  @type phase :: :broker | :topic | :codec | :command | :mapping | :configuration | :client
  @type class :: :timeout | :unavailable | :rate_limited | :protocol | :permanent | nil

  @type t :: %__MODULE__{
          code: atom(),
          phase: phase(),
          class: class(),
          message: String.t(),
          details: map()
        }

  @classes [:timeout, :unavailable, :rate_limited, :protocol, :permanent, nil]

  @enforce_keys [:code, :phase, :message]
  defexception [:code, :phase, :message, class: nil, details: %{}]

  @doc false
  @spec new(atom(), phase(), class(), String.t(), map()) :: t()
  def new(code, phase, class, message, details \\ %{})
      when is_atom(code) and is_atom(phase) and class in @classes and is_binary(message) and
             is_map(details) do
    %__MODULE__{code: code, phase: phase, class: class, message: message, details: details}
  end

  @doc "Returns the retry classification, `nil` when the failure is unclassified."
  @spec class(t()) :: class()
  def class(%__MODULE__{class: class}), do: class
end
