defmodule Wotex.Routines.Analysis do
  @moduledoc """
  Searches all paths of a small routine for one that breaks a rule.

  Tests try the cases that you think of. This module lets the Maude tool try every order of
  events for some simple shapes of routines: one write with or without a condition, its
  receipts, a delay, or two writes at the same time.

  You need the optional ExMaude 0.5.0 package and must say where the Maude program is. Run
  the analysis in your own task, because it can take long. Set the deadline before the task
  waits in a queue; preparing and searching must both finish before it. The Maude process is
  stopped afterwards.

  ## Check an example

  If a path breaks a rule, play it with the real kernel:

  | Shape | Module |
  | --- | --- |
  | One write | `Wotex.Routines.ProposalTrace` |
  | One write with a condition | `Wotex.Routines.ConditionTrace` |
  | Receipts, or a value that is already right | `Wotex.Routines.ReceiptTrace` |
  | A delay | `Wotex.Routines.DelayTrace` |
  | Two writes at the same time | `Wotex.Routines.ParallelTrace` |

  A good result is not permission to do an Action.
  """

  alias Wotex.Routines.{AnalysisExecution, AnalysisRequest, AnalysisResult, Error, Limits, Profile}

  @doc "Runs only installed queries against a current model and its complete expected evidence binding."
  @spec run(term(), term(), term(), Profile.t(), Limits.t()) ::
          {:ok, AnalysisResult.t()} | {:error, Error.t()}
  def run(model, request, options, profile, limits) do
    entered = System.monotonic_time(:millisecond)

    with :ok <- options(options),
         {:ok, prepared} <- AnalysisRequest.prepare(model, request, profile, limits) do
      deadline = min(options.deadline_ms, entered + request["effective_limits"]["total_ms"])
      AnalysisExecution.run(prepared, options.maude_path, deadline, &search/3)
    end
  end

  @doc """
  Compares a retained completed search with the current Program, scope and request.

  Supply current inputs independently of the result. The check regenerates the
  declared model, binds the request and compares the entire bounded completion,
  including the exact graph counts. No interpreter, clock or cache is consulted.

  A match establishes consistency only. The consumer must separately establish
  who produced the evidence, whether the runtime is still installed and whether
  the assumptions still hold. This check grants no admission or effect authority.
  """
  @spec verify_completion(term(), term(), term(), term(), Profile.t(), Limits.t()) ::
          :ok | {:error, Error.t()}
  def verify_completion(result, program, scope, request, profile, limits) do
    with {:ok, prepared} <- AnalysisRequest.for_program(program, scope, request, profile, limits) do
      AnalysisExecution.verify_completion(result, prepared)
    end
  end

  defp options(options)
       when is_map(options) and not is_struct(options) and map_size(options) == 2 do
    path = options[:maude_path]

    valid =
      Enum.sort(Map.keys(options)) == [:deadline_ms, :maude_path] and
        is_integer(options[:deadline_ms]) and is_binary(path) and byte_size(path) in 1..4096 and
        String.valid?(path) and not String.contains?(path, <<0>>) and Path.type(path) == :absolute

    if valid, do: :ok, else: Error.refusal(:invalid_analysis_options)
  end

  defp options(_), do: Error.refusal(:invalid_analysis_options)

  defp search(bytes, query, options) do
    if File.regular?(Keyword.fetch!(options, :maude_path)) and
         Code.ensure_loaded?(ExMaude.Verification.SearchRun) and
         to_string(Application.spec(:ex_maude, :vsn)) == "0.5.0" do
      arguments = [bytes, query, options]
      apply(ExMaude.Verification.SearchRun, :run, arguments)
    else
      {:error, :unavailable}
    end
  rescue
    _ -> {:error, :backend_error}
  catch
    _, _ -> {:error, :backend_error}
  end
end
