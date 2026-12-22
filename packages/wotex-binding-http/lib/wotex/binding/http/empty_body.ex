defmodule Wotex.Binding.HTTP.EmptyBody do
  @moduledoc """
  Says that an Action has no input.

  `nil` is different: it sends the JSON value `null`. Use `Wotex.Binding.HTTP.empty_body/0` to send nothing.
  """

  @type t :: %__MODULE__{}
  defstruct []

  @doc "Returns the immutable empty-body marker."
  @spec new() :: t()
  def new, do: %__MODULE__{}
end
