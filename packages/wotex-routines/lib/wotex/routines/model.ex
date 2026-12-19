defmodule Wotex.Routines.Model do
  @moduledoc """
  Inert, source-bound projections with explicit assumptions and omissions.

  The profiles cover one Boolean manual proposal, staged software receipts
  with or without unsent satisfaction under frozen time, a delay followed
  by one proposal at sampled elapsed times, a single changing observation,
  or two pending parallel writes on one target. Unsupported source or scope
  refuses before generation. A search establishes neither device behaviour
  nor execution safety.
  Compilation starts no worker and reads no filesystem, clock or configuration.
  """

  alias Wotex.Routines.{
    Compiler,
    ConditionModel,
    DelayModel,
    Error,
    Limits,
    ParallelModel,
    Profile,
    ReceiptModel,
    Validation
  }

  @scope %{
    "profile" => "proposal-prefix@1",
    "purpose" => "proposal_generation_only",
    "initial_history" => "no_existing_run",
    "time_policy" => "frozen_before_deadline",
    "environment" => "manual_and_cancel_one_original",
    "claims" => ~w(proposal_once fixed_absolute_proposal),
    "omissions" =>
      ~w(admission handoff receipts time_progress fact_changes multi_original_overlap authority complete_set_arbitration physical_effects)
  }
  @receipt_scope %{
    "profile" => "receipt-prefix@1",
    "purpose" => "software_receipt_transitions_only",
    "initial_history" => "no_existing_run",
    "time_policy" => "frozen_before_deadline",
    "environment" => "manual_staged_receipts_one_original",
    "claims" => ~w(proposal_once held_spend_retained completion_evidence stopped_continuation),
    "omissions" =>
      ~w(authority time_progress fact_changes multi_original_overlap complete_set_arbitration historical_receipts physical_effects)
  }
  @satisfaction_scope %{
    @receipt_scope
    | "profile" => "satisfaction-prefix@1",
      "purpose" => "unsent_satisfaction_and_receipts_only",
      "environment" => "manual_staged_receipts_frozen_matching_fact"
  }
  @condition_scope %{
    "profile" => "condition-prefix@1",
    "purpose" => "conditional_proposal_generation_only",
    "initial_history" => "no_existing_run",
    "time_policy" => "frozen_before_deadline",
    "environment" => "manual_resume_cancel_one_observation",
    "claims" => ~w(proposal_once condition_required stopped_continuation),
    "omissions" =>
      ~w(authority admission handoff receipts time_progress binding_changes multi_original_overlap complete_set_arbitration physical_effects)
  }
  @parallel_scope %{
    "profile" => "parallel-pending@1",
    "purpose" => "two_contributors_before_handoff",
    "initial_history" => "no_existing_run",
    "time_policy" => "frozen_before_deadline",
    "environment" => "manual_pair_one_program_one_target",
    "claims" => ~w(proposal_once held_spend_retained stopped_continuation),
    "omissions" =>
      ~w(authority handoff completion_receipts time_progress fact_changes multi_original_overlap external_membership external_reservations physical_effects)
  }
  @delay_scope %{
    "profile" => "delay-prefix@1",
    "purpose" => "software_delay_transitions_only",
    "initial_history" => "no_existing_run",
    "time_policy" => "elapsed_delay_boundary_samples",
    "environment" => "manual_resume_cancel_one_original",
    "claims" => ~w(proposal_once delay_not_early deadline_closed stopped_continuation),
    "omissions" =>
      ~w(authority admission handoff receipts other_time_samples utc_progress fact_changes multi_original_overlap complete_set_arbitration physical_effects)
  }
  @fields ~w(format program scope scope_digest model_bytes model_digest)
  @enforce_keys [:data]
  defstruct [:data]
  @type t :: %__MODULE__{data: map()}

  @doc "Regenerates a current Program and compiles only an explicitly supported scope."
  @spec compile(term(), term(), Profile.t(), Limits.t()) :: {:ok, t()} | {:error, Error.t()}
  def compile(program, scope, profile, limits) do
    with {:ok, program} <- Compiler.to_map(program, profile, limits),
         {:ok, scope, limits} <- Validation.admit(scope, limits, nil),
         :ok <- scope(scope),
         {:ok, bytes} <- project(program, scope["profile"]),
         {:ok, scope_digest} <- Validation.hash(scope, limits) do
      data = %{
        "format" => "wotex.routines.model@1",
        "program" => program,
        "scope" => scope,
        "scope_digest" => scope_digest,
        "model_bytes" => bytes,
        "model_digest" => digest(bytes)
      }

      with :ok <- Validation.bounded(data, limits), do: {:ok, %__MODULE__{data: data}}
    end
  end

  @doc "Checks the complete artifact by regenerating its retained Program/scope and model bytes."
  @spec to_map(term(), Profile.t(), Limits.t()) :: {:ok, map()} | {:error, Error.t()}
  def to_map(model, profile, limits) do
    with {:ok, data, _} <- Validation.admit(model, limits, __MODULE__),
         :ok <- Validation.fields(data, @fields),
         {:ok, current} <- compile(data["program"], data["scope"], profile, limits) do
      if current.data == data, do: {:ok, data}, else: Error.refusal(:stale_or_forged_model)
    end
  end

  @doc "Compares a regenerated artifact against the complete current Program and assumption scope."
  @spec current(term(), term(), term(), Profile.t(), Limits.t()) :: :ok | {:error, Error.t()}
  def current(model, program, scope, profile, limits) do
    with {:ok, existing} <- to_map(model, profile, limits),
         {:ok, current} <- compile(program, scope, profile, limits) do
      if current.data == existing, do: :ok, else: Error.refusal(:stale_model_binding)
    end
  end

  defp scope(data) do
    with :ok <- Validation.fields(data, ["policy_digest" | Map.keys(@scope)]),
         :ok <- Validation.digest(data["policy_digest"], "/policy_digest") do
      if Map.drop(data, ["policy_digest"]) in [
           @scope,
           @receipt_scope,
           @satisfaction_scope,
           @condition_scope,
           @parallel_scope,
           @delay_scope
         ],
         do: :ok,
         else: Error.refusal(:unsupported_model_scope, "/scope")
    end
  end

  # Witness checks run only after full Program regeneration.
  @doc false
  @spec proposal_program?(map()) :: boolean()
  def proposal_program?(program), do: match?({:ok, _, _}, selection(program, "proposal-prefix@1"))

  @doc false
  @spec condition_program?(map()) :: boolean()
  def condition_program?(program), do: match?({:ok, _, _}, selection(program, "condition-prefix@1"))

  defp project(program, "parallel-pending@1"), do: ParallelModel.compile(program)

  defp project(program, name) do
    with {:ok, basis, value} <- selection(program, name),
         do: render(name, program["ir"], basis, value)
  end

  defp selection(program, name) do
    source = program["source"]
    ir = program["ir"]
    context = program["context"]

    arity = if name == "condition-prefix@1", do: 2, else: 1

    with true <- source["parameters"] == %{} and context["definitions"] == [],
         true <- length(source["bindings"]) == arity and map_size(context["bindings"]) == arity,
         true <- ir["trigger"] == %{"kind" => "manual"},
         %{"kind" => "effect", "input" => value, "binding" => binding} = effect <- effect(ir, name),
         true <- is_boolean(value),
         true <- condition?(name, ir, context, binding),
         true <- name == "proposal-prefix@1" or effect["completion"] == "reported_match",
         reference = context["bindings"][binding]["basis"],
         basis =
           Enum.find(context["bases"], &(Map.take(&1, ~w(id version semantic_digest)) == reference)),
         true <-
           basis["value"]["type"] == "boolean" and
             basis["affordance"]["operation"] == "writeproperty" do
      {:ok, basis, value}
    else
      _ -> Error.refusal(:unsupported_model_scope, "/program")
    end
  end

  defp condition?("condition-prefix@1", ir, context, output),
    do: ConditionModel.supported?(ir, context, output)

  defp condition?(_, ir, _, _), do: ir["condition"] == [["literal", true]]

  defp effect(
         %{
           "steps" => %{
             "kind" => "sequence",
             "path" => [],
             "steps" => [
               %{"kind" => "delay", "path" => [0]},
               %{"path" => [1]} = effect
             ]
           }
         },
         "delay-prefix@1"
       ),
       do: effect

  defp effect(%{"steps" => %{"path" => []} = effect}, name) when name != "delay-prefix@1",
    do: effect

  defp effect(_, _), do: nil

  defp render("proposal-prefix@1", _, _, value), do: {:ok, bytes(value)}
  defp render("condition-prefix@1", _, _, value), do: {:ok, ConditionModel.bytes(value)}
  defp render("receipt-prefix@1", _, _, value), do: {:ok, ReceiptModel.bytes(value)}

  defp render("satisfaction-prefix@1", _, _, value),
    do: {:ok, ReceiptModel.satisfaction_bytes(value)}

  defp render("delay-prefix@1", ir, basis, value) do
    delay = hd(ir["steps"]["steps"])["duration_ms"]
    budget = ir["run_ms"]

    if delay >= 2 and delay <= budget - 2 and basis["timing"]["deadline_ms"] >= budget - delay,
      do: {:ok, DelayModel.bytes(value, delay, budget)},
      else: Error.refusal(:unsupported_model_scope, "/program")
  end

  defp bytes(value) do
    literal = if value, do: "true", else: "false"

    """
    mod ROUTINE-PROPOSAL-PREFIX is
      protecting NAT .
      protecting BOOL .
      sorts Phase State .
      ops fresh proposed cancelled : -> Phase [ctor] .
      op state : Phase Nat -> State [ctor] .
      op requested : -> Bool .
      eq requested = #{literal} .
      rl [manual-first] : state(fresh, 0) => state(proposed, 1) .
      rl [manual-repeat] : state(proposed, 1) => state(proposed, 1) .
      rl [cancel] : state(proposed, 1) => state(cancelled, 1) .
      rl [manual-stopped] : state(cancelled, 1) => state(cancelled, 1) .
      rl [cancel-repeat] : state(cancelled, 1) => state(cancelled, 1) .
    endm
    """
  end

  defp digest(bytes), do: "sha256:" <> Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
end
