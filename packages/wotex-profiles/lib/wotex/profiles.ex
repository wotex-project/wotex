defmodule Wotex.Profiles do
  @moduledoc """
  Turns raw device values into typed, exact ones, using device models kept as data.

    * `Wotex.Profiles.Definition` says what a value means
    * `Wotex.Profiles.Binding` says how a protocol addresses it
    * `Wotex.Profiles.Profile` says which values a device model has
    * `Wotex.Profiles.Compiler` checks that these fit together and match a device
    * `Wotex.Profiles.Interpreter` converts a raw value
    * `Wotex.Profiles.Unit` converts between units without rounding

  All of these are pure functions. A matching profile does not prove that a device
  is genuine or calibrated. The README has a complete example.
  """

  @version Mix.Project.config()[:version]

  @doc "Returns the package version."
  @spec version() :: String.t()
  def version, do: @version
end
