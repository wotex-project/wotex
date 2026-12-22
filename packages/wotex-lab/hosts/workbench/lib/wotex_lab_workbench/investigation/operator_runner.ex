defmodule WotexLabWorkbench.Investigation.OperatorRunner do
  @moduledoc """
  Calls BeamLens with the question.

  It passes on the time limit and returns the result unchanged. Checks and stopping are done in
  `WotexLabWorkbench.Investigation.Broker`. Tests can use another module here.
  """

  @doc false
  @spec run(pid(), String.t(), pos_integer()) :: term()
  def run(operator, prompt, timeout) do
    Beamlens.Operator.run(operator, %{reason: prompt}, timeout: timeout)
  end
end
