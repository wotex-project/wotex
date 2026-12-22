defmodule Wotex.Runtime.Codec.Decoder do
  @moduledoc """
  A function that turns bytes into a value.

  Implement `c:decode/3`. You get the bytes, metadata and configuration, and return a tree of
  `Wotex.Runtime.Codec.Value`. Do not read files, use the network or change anything. Check your
  own input and output against the format that you support.

  The configuration never contains secrets.
  """
  @type refusal :: :invalid_input | :unsupported_format | :unsupported_value | :output_limit
  @doc "Decodes deterministically or returns a fixed contract refusal."
  @callback decode(binary(), map(), map()) :: {:ok, map()} | {:error, refusal()}
end
