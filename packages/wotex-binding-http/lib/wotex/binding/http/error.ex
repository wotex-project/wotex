defmodule Wotex.Binding.HTTP.Error do
  @moduledoc """
  An error from the HTTP binding.

  Use `code`, `phase` and `class` in your code. Errors and exceptions of your client are left out, because they can
  contain a password.

  | Class | Cause | Can be tried again |
  | --- | --- | --- |
  | `:timeout` | Status 408, or no answer in time | yes |
  | `:rate_limited` | Status 429 | yes |
  | `:unavailable` | Status 502, 503 or 504, or your client failed | yes |
  | `:protocol` | The answer or your client did something wrong | no |
  | `:permanent` | Everything else, such as a wrong Form or setting | no |

  `Wotex.Runtime` copies the code, phase and class to its own error, and `Wotex.Runtime.Retry.decision/3` uses them.
  Even with "yes", an Action may already have been done.
  """

  @type phase ::
          :configuration
          | :form
          | :request
          | :response
          | :codec
          | :client
          | :subscription

  @type class :: :timeout | :unavailable | :rate_limited | :protocol | :permanent | nil

  @type t :: %__MODULE__{
          code: atom(),
          phase: phase(),
          class: class(),
          message: String.t(),
          details: map()
        }

  @classes [:timeout, :unavailable, :rate_limited, :protocol, :permanent]

  @enforce_keys [:code, :phase, :message]
  defexception [:code, :phase, :message, class: :permanent, details: %{}]

  @doc false
  @spec new(atom(), phase(), String.t(), map(), class()) :: t()
  def new(code, phase, message, details \\ %{}, class \\ :permanent)
      when is_atom(code) and is_atom(phase) and is_binary(message) and is_map(details) and
             class in @classes do
    %__MODULE__{code: code, phase: phase, class: class, message: message, details: details}
  end

  @doc "Returns the retry classification of a binding failure."
  @spec class(t()) :: class()
  def class(%__MODULE__{class: class}), do: class
end
