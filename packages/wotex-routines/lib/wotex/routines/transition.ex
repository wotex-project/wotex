defmodule Wotex.Routines.Transition do
  @moduledoc """
  Checks a result of the kernel in a second, independent way.

  `verify/8` takes the inputs of `Wotex.Routines.Kernel.advance/7` and a result, and says
  whether the result is right. It does not use the kernel for this, so a mistake in the
  kernel does not hide itself. Use it before you save a result that came from another
  computer or an older version.

  Take the inputs from your own storage, not from the result.

  It returns `:ok`, or an error:

  | Code | Cause |
  | --- | --- |
  | `:invalid_transition` | The result does not follow from the inputs |
  | Another code | One of the inputs is wrong; `path` says where |

  It compares the run and its receipts, the trigger, the outcome and every proposal in
  order. Inputs and result together must fit in the limits.

  `:ok` means that the result was right for that moment. Before you do an Action, still
  check that it is current and permitted.
  """

  alias Wotex.Routines.{
    ClockBasis,
    Compiler,
    Edge,
    Error,
    Event,
    ExecutionPrior,
    Limits,
    Profile,
    Run,
    Snapshot,
    Time,
    TransitionChecks,
    TransitionEdge,
    TransitionObservation,
    TransitionRun,
    Validation
  }

  @doc "Checks the complete claimed point relation without advancing the forward engine."
  @spec verify(term(), term(), term(), term(), term(), term(), Profile.t(), Limits.t()) ::
          :ok | {:error, Error.t()}
  def verify(program, event, snapshot, time, prior, claimed, profile, limits) do
    with {:ok, profile} <- Profile.new(profile),
         {:ok, limits} <- Limits.new(limits),
         {:ok, program} <- Compiler.to_map(program, profile, limits),
         {:ok, event} <- Event.to_map(event, limits),
         {:ok, snapshot} <- Snapshot.for_program(snapshot, program, profile, limits),
         {:ok, time} <- Time.to_map(time, limits),
         {:ok, prior} <- ExecutionPrior.for_program(prior, program, limits),
         {:ok, result, _} <- Validation.admit(claimed, limits, nil),
         :ok <- Validation.fields(result, ~w(run proposals outcome edge basis)),
         :ok <- envelope(program, event, snapshot, time, prior, result, profile, limits),
         :ok <- correspondence(program, event, snapshot, time, prior),
         :ok <- result_shape(result, program, limits),
         :ok <- basis(result, program, event, snapshot, time, prior) do
      c = %{
        program: program,
        event: event,
        snapshot: snapshot,
        time: time,
        prior: prior,
        before: prior["original"],
        result: result,
        profile: profile,
        limits: limits,
        values: TransitionObservation.values(program, snapshot, time, limits)
      }

      with {:ok, eligible} <- TransitionEdge.verify(c, result["edge"]),
           do: TransitionRun.verify(c, eligible)
    end
  end

  defp envelope(program, event, snapshot, time, prior, result, profile, limits) do
    Validation.bounded(
      %{
        "program" => program,
        "event" => event,
        "snapshot" => snapshot,
        "time" => time,
        "prior" => prior,
        "claimed_result" => result,
        "profile" => profile.data,
        "json_limits" => limits.data
      },
      limits
    )
  end

  defp correspondence(program, event, snapshot, time, prior) do
    original = prior["original"]

    cond do
      event["program_digest"] != program["ir_digest"] ->
        Error.refusal(:foreign_event)

      original == nil and event["kind"] in ~w(admission handoff result cancel resume satisfied) ->
        Error.refusal(:missing_original)

      original == nil and program["ir_digest"] not in snapshot["active_programs"] ->
        Error.refusal(:inactive_program)

      true ->
        history(original, prior["busy"], event, time)
    end
  end

  defp history(original, busy, event, time) do
    cond do
      original != nil and original["original"] != event["original"] ->
        Error.refusal(:foreign_original)

      original == nil and busy != nil and busy["original"] == event["original"] ->
        Error.refusal(:missing_original)

      original != nil and
          Map.get(original, "time_format", "wotex.routines.time@1") != ClockBasis.format(time) ->
        Error.refusal(:clock_format_mismatch)

      true ->
        :ok
    end
  end

  defp result_shape(result, program, limits) do
    with :ok <- TransitionChecks.condition(is_list(result["proposals"]), "/proposals"),
         :ok <- retained_run(result["run"], program, limits) do
      retained_edge(result["edge"], program, limits)
    end
  end

  defp retained_run(nil, _, _), do: :ok

  defp retained_run(run, program, limits) do
    with {:ok, _} <- Run.for_program(run, program, limits), do: :ok
  end

  defp retained_edge(nil, _, _), do: :ok

  defp retained_edge(edge, program, limits) do
    with {:ok, _} <- Edge.for_program(edge, program, limits), do: :ok
  end

  defp basis(result, program, event, snapshot, time, prior) do
    TransitionChecks.equal(
      result["basis"],
      %{
        "program_digest" => program["ir_digest"],
        "source_digest" => program["source_digest"],
        "compiler_basis" => program["context"]["compiler_basis"],
        "event" => event,
        "prior" => prior,
        "snapshot" => snapshot,
        "time" => time
      },
      "/basis"
    )
  end
end
