defmodule Wotex.Lab.Error do
  @moduledoc """
  An error from the Lab.

  | Field | Meaning |
  | --- | --- |
  | `code` | What went wrong |
  | `phase` | Where, for example while composing or in an adapter |
  | `path` | Which part of the input |
  | `class` | For a transport: the kind of error, which `Wotex.Runtime` uses |

  Use these in your code and not the text. If you create an error, do not put passwords or input in it.
  """

  @type class :: :timeout | :unavailable | :rate_limited | :protocol | :permanent | nil

  @typedoc """
  An error with a code and the phase in which it occurred. The message never has your data.
  """
  @type t :: %__MODULE__{
          code: atom(),
          phase: atom(),
          path: String.t() | nil,
          message: String.t(),
          details: map(),
          class: class()
        }

  @enforce_keys [:code, :phase, :message]
  defexception [:code, :phase, :message, path: nil, details: %{}, class: nil]

  @doc "Builds an error without embedding caller configuration or secrets."
  @spec new(atom(), atom(), String.t(), keyword()) :: t()
  def new(code, phase, message, opts \\ []) when is_atom(code) and is_atom(phase) do
    %__MODULE__{
      code: code,
      phase: phase,
      message: message,
      path: Keyword.get(opts, :path),
      details: Keyword.get(opts, :details, %{}),
      class: Keyword.get(opts, :class)
    }
  end
end
