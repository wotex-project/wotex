defmodule Wotex.Conformance.Error do
  @moduledoc """
  An error from this package.

  Use `code` and `phase` in your code; `phases/0` lists the phases. `path` says where the problem is, as
  a JSON Pointer, or is `nil`.

  The text of `message` can change in a new version. An error never contains the output of the tested
  program, so you can log it.
  """

  alias Wotex.Conformance.Pointer

  @phases [
    :input,
    :value,
    :limits,
    :claim,
    :vector,
    :subject,
    :corpus,
    :artifact,
    :target,
    :protocol,
    :result,
    :report,
    :environment,
    :runner
  ]

  @enforce_keys [:code, :phase, :message]
  defexception [:code, :phase, :message, path: nil, details: %{}]

  @type phase ::
          :input
          | :value
          | :limits
          | :claim
          | :vector
          | :subject
          | :corpus
          | :artifact
          | :target
          | :protocol
          | :result
          | :report
          | :environment
          | :runner

  @type t :: %__MODULE__{
          code: atom(),
          phase: phase(),
          message: String.t(),
          path: String.t() | nil,
          details: map()
        }

  @doc "Returns the closed conformance error phase vocabulary."
  @spec phases() :: [phase(), ...]
  def phases, do: @phases

  @doc """
  Builds a structured error for one contract phase.

  Options are `:path`, a list of JSON Pointer segments addressing the rejected
  member, and `:details`, a bounded map of identifiers and limits. An empty or
  absent segment list records `nil`, meaning no single member is implicated.
  """
  @spec new(atom(), phase(), String.t(), keyword()) :: t()
  def new(code, phase, message, options \\ [])
      when is_atom(code) and phase in @phases and is_binary(message) and is_list(options) do
    %__MODULE__{
      code: code,
      phase: phase,
      message: message,
      path: path(Keyword.get(options, :path, [])),
      details: Keyword.get(options, :details, %{})
    }
  end

  defp path([]), do: nil
  defp path(nil), do: nil
  defp path(segments) when is_list(segments), do: Pointer.encode(segments)
end
