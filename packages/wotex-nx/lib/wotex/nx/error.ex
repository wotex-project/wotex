defmodule Wotex.Nx.Error do
  @moduledoc """
  An error from this package.

  Use `code` and `phase` in your code. `phase` says where it happened: creating a value, choosing
  a window, encoding, converting a unit, decoding or checking a limit. `details` can have the
  expected and actual shape or the name of a field.

  The text of `message` can change in a new version. A bug or a problem in Nx itself still raises
  an exception.
  """

  @typedoc "The stage at which a numerical contract was rejected."
  @type phase :: :construction | :window | :encoding | :unit | :output | :limit

  @typedoc "A stable error code, processing phase, readable message, and structured details."
  @type t :: %__MODULE__{
          code: atom(),
          phase: phase(),
          message: String.t(),
          details: map()
        }

  @enforce_keys [:code, :phase, :message]
  defexception [:code, :phase, :message, details: %{}]

  @doc false
  @spec new(atom(), phase(), String.t(), map()) :: t()
  def new(code, phase, message, details \\ %{})
      when is_atom(code) and is_atom(phase) and is_binary(message) and is_map(details) do
    %__MODULE__{code: code, phase: phase, message: message, details: details}
  end
end
