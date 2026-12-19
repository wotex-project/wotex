defmodule Wotex.Routines.Analysis do
  @moduledoc """
  Executes regenerated models for conditional or unconditional proposals,
  receipts, satisfaction, delay and two pending parallel writes under
  one deadline.

  For a concrete path use `Wotex.Routines.ProposalTrace`,
  `Wotex.Routines.ConditionTrace`, `Wotex.Routines.ReceiptTrace`
  (receipts or satisfaction), `Wotex.Routines.DelayTrace` or
  `Wotex.Routines.ParallelTrace` (two pending writes).
  Each checks a complete Witness against the bound model and request.

  The consumer owns the task, bounded queue and concurrency. Establish the VM
  monotonic deadline before queueing; preparation and both disposable searches
  share it. Results never authorize admission. ExMaude 0.5.0 is optional and the
  interpreter is supplied explicitly. No persistent worker starts on loading.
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
