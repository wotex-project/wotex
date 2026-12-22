defmodule Wotex.Routines do
  @moduledoc """
  Automation rules that return proposals instead of controlling devices.

  A routine has a trigger, a condition and steps. `Wotex.Routines.Compiler` turns
  one into a program, and `Wotex.Routines.Kernel` works out what should happen when
  something changes. Your application checks each proposal and carries it out.

  ## Where to start

    * Write and compile a routine: `Wotex.Routines.Source` and
      `Wotex.Routines.Compiler`
    * Describe a device capability: `Wotex.Routines.Basis`
    * Evaluate one routine: `Wotex.Routines.Kernel`
    * Evaluate routines that share devices: `Wotex.Routines.Collection` and
      `Wotex.Routines.Arbitration`
    * Schedule: `Wotex.Routines.Temporal`, `Wotex.Routines.Civil` and
      `Wotex.Routines.Calendar`
    * Check a saved result: `Wotex.Routines.Transition` and
      `Wotex.Routines.Decision`

  Everything except `Wotex.Routines.Driver` and `Wotex.Routines.Analysis` is a pure
  function of its arguments. The README has a complete example.
  """

  @version Mix.Project.config()[:version]

  @doc """
  Returns the package version.

      iex> is_binary(Wotex.Routines.version())
      true
  """
  @spec version() :: String.t()
  def version, do: @version
end
