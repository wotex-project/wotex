defmodule Wotex.Lab.Component do
  @moduledoc """
  Does the steps of a scenario.

  You implement this together with `Wotex.Lab.Plugin`. `execute/3` gets the operation and input from the scenario, and a
  context with:

  - the IDs of the run and step, and a seed for random numbers;
  - the time that is left, in milliseconds;
  - the Lab, a private folder and the processes that were started for you;
  - the results of the steps that this one depends on.

  Return `{:ok, value}` or `{:error, %Wotex.Lab.Error{}}`. Anything else, or an exception, makes the step fail, but not the
  Lab.
  """

  @type context :: %{
          attempt_id: String.t(),
          step_id: String.t(),
          seed: non_neg_integer(),
          remaining_ms: non_neg_integer(),
          instance: pid(),
          work_dir: Path.t(),
          children: [pid()],
          results: %{String.t() => term()},
          budgets: map()
        }

  @doc "Executes one typed step."
  @callback execute(String.t(), term(), context()) :: {:ok, term()} | {:error, Wotex.Lab.Error.t()}
end
