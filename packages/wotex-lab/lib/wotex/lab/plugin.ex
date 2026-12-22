defmodule Wotex.Lab.Plugin do
  @moduledoc """
  Adds your own part to a Lab.

  You implement this with an ID, a list of capabilities, the processes to start and a description. The Lab starts nothing by
  itself: you start the processes that the plugin returns.

  A plugin is code that you trust. Never choose one by a name from a scenario or a request.
  """

  @doc "Returns a stable string identifier without dynamically creating atoms."
  @callback id() :: String.t()

  @doc "Lists supported Lab capability IDs."
  @callback capabilities() :: [String.t()]

  @doc "Returns the child specifications for one Lab."
  @callback child_specs(keyword()) :: [Supervisor.child_spec()]

  @doc "Returns public JSON-compatible identity, dependency and ownership metadata."
  @callback manifest() :: map()
end
