defmodule Wotex.Lab do
  @moduledoc """
  Runs experiments with connected Things and Nx, each isolated from the others.

  Add `{Wotex.Lab, id: "room-a"}` to your supervisor. Each Lab has two groups of
  processes, Things and sessions, with a limit for each. Use `start_child/3` and
  `stop_child/3` to manage them.

  Several Labs can run side by side. They share no names or settings, and loading the
  package starts none.

  Only pass child specifications that you wrote yourself to `start_child/3`. Never build
  one from a scenario file or network input, because it names code to run.

  To see a first result without starting a Lab, call `Wotex.Lab.Examples.Thermal.run/0`.
  """

  @doc "Returns a child specification for your supervisor, with the ID that you give."
  @spec child_spec(keyword()) :: Supervisor.child_spec()
  defdelegate child_spec(opts), to: Wotex.Lab.Supervisor

  @doc "Starts a Lab supervisor; requires `:id`, with optional `:name` and `:max_children`."
  @spec start_link(keyword()) :: Supervisor.on_start() | {:error, Wotex.Lab.Error.t()}
  defdelegate start_link(opts), to: Wotex.Lab.Supervisor

  @doc "Starts a trusted child specification under a live instance's Thing or session supervisor."
  @spec start_child(pid(), :things | :sessions, Supervisor.child_spec() | {module(), term()}) ::
          DynamicSupervisor.on_start_child() | {:error, Wotex.Lab.Error.t()}
  defdelegate start_child(instance, role, child), to: Wotex.Lab.Supervisor

  @doc "Terminates a child started under a live instance's Thing or session supervisor."
  @spec stop_child(pid(), :things | :sessions, pid()) ::
          :ok | {:error, Wotex.Lab.Error.t() | :not_found}
  defdelegate stop_child(instance, role, child), to: Wotex.Lab.Supervisor
end
