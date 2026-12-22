defmodule Wotex.Conformance.Report do
  @moduledoc """
  The result of testing one library file with one collection of cases.

  | Function | Use |
  | --- | --- |
  | `encode/1` | Write the report as JSON |
  | `to_map/2` | Get it as a map |
  | `new/5` | Create one; `Wotex.Conformance.Runner` does this for you |

  The summary counts passed, failed, unsupported and not run cases and problems with the test itself
  separately. The report has a digest of all other fields, so a change can be seen.

  A report is about exactly this file, these cases and this computer. It is not a W3C certificate and
  says nothing about another version.
  """

  alias Wotex.Conformance.{Canonical, Environment, Error, Result, Subject}

  @schema_version "1.0"
  @statuses ~w(pass fail unsupported not_run infrastructure_error)

  @enforce_keys [
    :schema_version,
    :run_id,
    :subject,
    :corpus_digest,
    :generated_at,
    :environment,
    :results,
    :summary,
    :digest
  ]
  defstruct [
    :schema_version,
    :run_id,
    :subject,
    :corpus_digest,
    :generated_at,
    :environment,
    :results,
    :summary,
    :digest
  ]

  @type t :: %__MODULE__{
          schema_version: String.t(),
          run_id: String.t(),
          subject: Subject.t(),
          corpus_digest: String.t(),
          generated_at: String.t(),
          environment: map(),
          results: [Result.t()],
          summary: %{String.t() => non_neg_integer()},
          digest: String.t()
        }

  @doc "Builds a deterministic report from one subject, corpus digest, and result set."
  @spec new(Subject.t(), String.t(), DateTime.t(), map(), [Result.t()]) ::
          {:ok, t()} | {:error, Error.t()}
  def new(%Subject{} = subject, corpus_digest, %DateTime{} = generated_at, environment, results)
      when is_list(results) do
    with :ok <- validate_digest(corpus_digest),
         {:ok, environment} <- Environment.validate(environment),
         :ok <- validate_results(results),
         sorted_results = Enum.sort_by(results, & &1.vector_id),
         {:ok, generated_at} <- normalize_time(generated_at),
         {:ok, run_id} <- run_id(subject, corpus_digest, generated_at, environment),
         report = %__MODULE__{
           schema_version: @schema_version,
           run_id: run_id,
           subject: subject,
           corpus_digest: corpus_digest,
           generated_at: generated_at,
           environment: environment,
           results: sorted_results,
           summary: summarize(sorted_results),
           digest: ""
         },
         {:ok, digest} <- Canonical.digest(to_map(report, include_digest: false)) do
      {:ok, %{report | digest: digest}}
    end
  end

  def new(%Subject{}, _, _, _, _) do
    {:error, Error.new(:invalid_report_input, :report, "report inputs are invalid")}
  end

  @doc "Serializes a report, optionally omitting its digest with `include_digest: false`."
  @spec to_map(t(), keyword()) :: map()
  def to_map(%__MODULE__{} = report, options \\ []) do
    map = %{
      "schema_version" => report.schema_version,
      "run_id" => report.run_id,
      "subject" => Subject.to_map(report.subject),
      "corpus_digest" => report.corpus_digest,
      "generated_at" => report.generated_at,
      "environment" => report.environment,
      "results" => Enum.map(report.results, &Result.to_map/1),
      "summary" => report.summary
    }

    if Keyword.get(options, :include_digest, true) do
      Map.put(map, "digest", report.digest)
    else
      map
    end
  end

  @doc "Encodes a report using the project canonical JSON form."
  @spec encode(t()) :: {:ok, binary()} | {:error, Error.t()}
  def encode(%__MODULE__{} = report), do: Canonical.encode(to_map(report))

  defp validate_digest(digest) do
    if Canonical.valid_digest?(digest) do
      :ok
    else
      {:error, Error.new(:invalid_digest, :report, "corpus digest must be lowercase SHA-256")}
    end
  end

  defp normalize_time(generated_at) do
    case DateTime.shift_zone(generated_at, "Etc/UTC") do
      {:ok, utc} ->
        {:ok, DateTime.to_iso8601(utc)}

      {:error, _} ->
        {:error,
         Error.new(:invalid_generated_at, :report, "generated_at could not be normalized to UTC")}
    end
  end

  defp validate_results(results) do
    cond do
      not Enum.all?(results, &match?(%Result{}, &1)) ->
        {:error, Error.new(:invalid_type, :report, "results must contain result values")}

      duplicate?(Enum.map(results, & &1.vector_id)) ->
        {:error,
         Error.new(:duplicate_vector_result, :report, "results contain duplicate vector IDs")}

      true ->
        :ok
    end
  end

  defp duplicate?(entries), do: length(entries) != MapSet.size(MapSet.new(entries))

  defp summarize(results) do
    initial = Map.new(@statuses, &{&1, 0})

    Enum.reduce(results, initial, fn result, summary ->
      Map.update!(summary, Atom.to_string(result.status), &(&1 + 1))
    end)
  end

  defp run_id(subject, corpus_digest, generated_at, environment) do
    Canonical.digest(%{
      "subject" => Subject.to_map(subject),
      "corpus_digest" => corpus_digest,
      "generated_at" => generated_at,
      "environment" => environment
    })
  end
end
