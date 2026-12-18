defmodule Wotex.Streams do
  @moduledoc """
  Shared result types for explicit streaming protocol boundaries.

  Validate all input with `Wotex.Streams.Limits` and `Wotex.Streams.Descriptor`
  before selecting a port. A delivery status contains no physical effect claim.
  """

  @version Mix.Project.config()[:version]

  @typedoc "A closed map with a code string and a redacted path of field names and indexes."
  @type error :: %{optional(<<_::32>>) => String.t() | [String.t() | non_neg_integer()]}

  @doc "The package version."
  @spec version() :: String.t()
  def version, do: @version
end
