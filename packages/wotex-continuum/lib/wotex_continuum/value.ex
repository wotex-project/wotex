defmodule WotexContinuum.Value do
  @moduledoc """
  What every message module can do.

  `from_map/1` checks a map and returns a struct. `to_map/1` turns it back into a map for JSON.
  `new/1` is the same as `from_map/1`, except in `WotexContinuum.Limits`, where it takes options.

  Use `WotexContinuum.from_map/1` if you do not know the kind. If you expect one kind, use the module of
  that kind, so that the sender cannot choose another.
  """

  @doc """
  Returns the exact discriminator used in the value's encoded `kind` field.

  The result is stable wire vocabulary, not an Elixir module name.
  """
  @callback kind() :: String.t()

  @doc """
  Validates an untrusted map and returns an inert continuum value.

  Implementations accept documented atom or string keys, reject unknown or
  malformed contract data, and return a structured `WotexContinuum.Error` for
  expected failures. Construction performs no I/O and invokes no Action. An
  already accepted struct is revalidated instead of trusted.
  """
  @callback from_map(map() | struct()) :: {:ok, struct()} | {:error, WotexContinuum.Error.t()}

  @doc """
  Projects an accepted value into its string-keyed wire representation.

  The returned map is suitable for `WotexContinuum.Codec`; it remains ordinary
  data and does not imply that a consumer admitted it as canonical state.
  """
  @callback to_map(struct()) :: map()
end
