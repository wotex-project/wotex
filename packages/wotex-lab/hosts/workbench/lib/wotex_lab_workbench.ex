defmodule WotexLabWorkbench do
  @moduledoc """
  The Workbench: a web page to try the Lab.

  It uses only public functions of the WoTEx packages. A user's experiments and Things are in a
  room, which belongs to the browser session and ends with it.
  """

  @version Mix.Project.config()[:version]

  @doc "The host version recorded as the evidence revision."
  @spec version() :: String.t()
  def version, do: @version

  @doc "The explicit Lab instance name owned by this host."
  @spec lab() :: atom()
  def lab, do: WotexLabWorkbench.Lab
end
