defmodule Wotex.Runtime.Implementation.Lifecycle do
  @moduledoc """
  Keeps track of whether an instance is starting, ready, stopping or stopped.

  This is a value without a process. You start and stop the instance, and call `transition/2`
  with what happened. It returns the new state, or an error if that cannot happen now. For
  example, an instance is stopped only after you confirmed that everything is cleaned up.

  A stopped instance does not start again. Make a new plan and use `replace/3` to go from the
  old to the new one.

  If several observations share an instance, close only the one that ends. A new observation
  needs its own ID and credentials. Tell the old receiver that it may have missed something.
  """

  alias Wotex.Runtime.Implementation.{Admission, Error, Grammar, InstanceKey, Plan}

  @fields [:instance_key, :admission_sha256, :state, :reason, :cleanup_outcome]
  @events [:type, :instance_key, :reason, :cleanup_outcome]
  @states ~w(admitted starting ready draining failed stopped rejected)a
  @types ~w(start ready drain cancel revoke expire revalidation_failed failure owner_lost transport_lost cleanup_confirmed cleanup_failed)a
  @admission_reasons ~w(invalid_descriptor limit_exceeded unsupported_schema registration_missing
    duplicate_registration incompatible_api incompatible_binding unsupported_requirement
    unsupported_cell artifact_unverified target_mismatch identity_mismatch deployment_mutable
    trust_unavailable trust_expired trust_revoked rollback_denied permission_denied security_denied
    enforcement_unavailable invalid_configuration invalid_admission_inputs stale_admission
    invalid_instance stale_generation)a
  @reasons @admission_reasons ++
             ~w(invalid_transition instance_not_ready instance_draining
    startup_failed deadline_exceeded overloaded protocol_fault correlation_failed owner_lost
    session_lost effect_unknown cleanup_unconfirmed state_incompatible)a

  @type t :: %__MODULE__{
          instance_key: InstanceKey.t(),
          admission_sha256: String.t(),
          state: atom(),
          reason: atom() | nil,
          cleanup_outcome: atom() | nil
        }
  defstruct @fields

  @doc "Constructs a passive admitted lifecycle from a revalidated implementation Plan."
  @spec new(term()) :: {:ok, t()} | {:error, Error.t()}
  def new(plan) do
    with :ok <- Plan.validate(plan) do
      {:ok,
       %__MODULE__{
         instance_key: plan.instance_key,
         admission_sha256: plan.admission.sha256,
         state: :admitted
       }}
    end
  end

  @doc """
  Applies one closed, generation-bound consumer or binding observation.

  Before startup, report failed admission revalidation with
  `:revalidation_failed`, the admission error code and a nil cleanup outcome.
  The rejected generation cannot start.
  """
  @spec transition(term(), term()) :: {:ok, t()} | {:error, Error.t()}
  def transition(lifecycle, event) do
    with :ok <- validate(lifecycle),
         :ok <- event_shape(event),
         :ok <- correlation(lifecycle.instance_key, event.instance_key),
         {:ok, state, cleanup} <- next(lifecycle.state, event) do
      {:ok,
       %{
         lifecycle
         | state: state,
           cleanup_outcome: cleanup,
           reason: reason(lifecycle.reason, event.reason)
       }}
    end
  end

  @doc """
  Checks a proposed generation change against the candidate's current inputs.

  Pass the previous and candidate `{lifecycle, plan}` pairs at the consumer's
  serialized route change. Keep one immutable plan per generation and reject
  previously used generations even after a restart.

  At a message boundary, two ready stateless instances yield a draining
  previous instance and the ready candidate. For an exclusive store, the
  previous instance must already be stopped. An admitted candidate moves
  only to starting. Verify local cleanup, store identity and readiness in
  the binding before routing work.

  Returns `{:ok, previous, candidate}` with the two resulting lifecycle
  values or a refusal. This function neither authenticates observations
  nor updates a route, opens resources or replays work.
  """
  @spec replace(term(), term(), term()) :: {:ok, t(), t()} | {:error, Error.t()}
  def replace({previous, prior_plan}, {candidate, plan}, inputs) do
    with :ok <- paired(previous, prior_plan),
         :ok <- paired(candidate, plan),
         :ok <- successor(previous.instance_key, candidate.instance_key),
         {:ok, mode} <- replacement_mode(prior_plan.admission, plan.admission),
         :ok <- Admission.revalidate(plan.admission, inputs) do
      replace_pair(mode, previous, candidate)
    end
  end

  def replace(_, _, _), do: failure(:invalid_instance)

  defp paired(lifecycle, plan) do
    with :ok <- validate(lifecycle),
         :ok <- Plan.validate(plan),
         :ok <- correlation(lifecycle.instance_key, plan.instance_key) do
      if lifecycle.admission_sha256 == plan.admission.sha256,
        do: :ok,
        else: failure(:identity_mismatch)
    end
  end

  defp successor(previous, candidate) do
    cond do
      previous.consumer_scope != candidate.consumer_scope or
          previous.instance_id != candidate.instance_id ->
        failure(:invalid_instance)

      candidate.generation <= previous.generation ->
        failure(:stale_generation)

      true ->
        :ok
    end
  end

  defp replacement_mode(previous, candidate) do
    prior = previous.descriptor.value
    next = candidate.descriptor.value

    if prior["kind"] == next["kind"] and prior["state"] == next["state"] and
         prior["api"]["id"] == next["api"]["id"] and
         Grammar.compatible?(prior["api"]["version"], next["api"]["version"]) and
         previous.registration.value["codec_contract"] ==
           candidate.registration.value["codec_contract"] do
      mode(next["state"], prior["permissions"], next["permissions"])
    else
      failure(:state_incompatible)
    end
  end

  defp mode(
         %{
           "scope" => "stateless",
           "continuity" => "none",
           "format" => nil,
           "update_mode" => "message_boundary"
         },
         prior,
         next
       ) do
    if Enum.any?(prior ++ next, &(&1["kind"] == "store")),
      do: failure(:state_incompatible),
      else: {:ok, :switch}
  end

  defp mode(%{"scope" => "consumer_instance", "update_mode" => "stop_reopen"}, _, _),
    do: {:ok, :reopen}

  defp mode(_, _, _), do: failure(:state_incompatible)

  defp replace_pair(:switch, %{state: :ready} = previous, %{state: :ready} = candidate),
    do: {:ok, %{previous | state: :draining}, candidate}

  defp replace_pair(:reopen, %{state: state}, _) when state != :stopped,
    do: failure(:cleanup_unconfirmed)

  defp replace_pair(:reopen, previous, %{state: :admitted} = candidate),
    do: {:ok, previous, %{candidate | state: :starting}}

  defp replace_pair(_, _, _), do: failure(:instance_not_ready)

  @doc "Returns the five validated fields as JSON-compatible labels and identity."
  @spec to_map(term()) :: map() | {:error, Error.t()}
  def to_map(lifecycle) do
    with :ok <- validate(lifecycle) do
      %{
        "instance_key" => %{
          "consumer_scope" => lifecycle.instance_key.consumer_scope,
          "instance_id" => lifecycle.instance_key.instance_id,
          "generation" => lifecycle.instance_key.generation
        },
        "admission_sha256" => lifecycle.admission_sha256,
        "state" => Atom.to_string(lifecycle.state),
        "reason" => label(lifecycle.reason),
        "cleanup_outcome" => label(lifecycle.cleanup_outcome)
      }
    end
  end

  @doc false
  @spec validate(term()) :: :ok | {:error, Error.t()}
  def validate(%__MODULE__{} = value) do
    if Grammar.closed?(Map.from_struct(value), @fields) and
         InstanceKey.valid?(value.instance_key) and Grammar.digest?(value.admission_sha256) and
         value.state in @states and reason?(value.reason) and outcome?(value) do
      :ok
    else
      failure(:invalid_instance)
    end
  end

  def validate(_), do: failure(:invalid_instance)

  defp event_shape(event) do
    cond do
      not Grammar.closed?(event, @events) ->
        failure(:invalid_transition)

      not InstanceKey.valid?(event.instance_key) ->
        failure(:invalid_instance)

      event.type not in @types or not reason?(event.reason) ->
        failure(:invalid_transition)

      event.cleanup_outcome not in [nil, :pending, :confirmed_local, :unconfirmed] ->
        failure(:invalid_transition)

      true ->
        :ok
    end
  end

  defp correlation(key, key), do: :ok

  defp correlation(key, other) do
    if key.consumer_scope == other.consumer_scope and key.instance_id == other.instance_id,
      do: failure(:stale_generation),
      else: failure(:invalid_instance)
  end

  defp next(:admitted, %{type: :start, reason: nil, cleanup_outcome: nil}),
    do: {:ok, :starting, nil}

  defp next(:admitted, %{type: type, cleanup_outcome: nil}) when type in [:revoke, :expire],
    do: {:ok, :rejected, nil}

  defp next(:admitted, %{type: :revalidation_failed, reason: reason, cleanup_outcome: nil})
       when reason in @admission_reasons,
       do: {:ok, :rejected, nil}

  defp next(:starting, %{type: :ready, reason: nil, cleanup_outcome: nil}),
    do: {:ok, :ready, nil}

  defp next(:starting, %{type: type, cleanup_outcome: nil}) when type in [:cancel, :revoke],
    do: {:ok, :draining, nil}

  defp next(:starting, %{type: :expire, cleanup_outcome: nil}),
    do: {:ok, :failed, :pending}

  defp next(:ready, %{type: type, cleanup_outcome: nil}) when type in [:drain, :revoke, :expire],
    do: {:ok, :draining, nil}

  defp next(state, %{type: type, reason: reason, cleanup_outcome: cleanup})
       when state in [:starting, :ready, :draining] and
              type in [:failure, :owner_lost, :transport_lost] and not is_nil(reason) and
              cleanup in [:pending, :unconfirmed],
       do: {:ok, :failed, cleanup}

  defp next(state, %{type: :cleanup_confirmed, cleanup_outcome: :confirmed_local})
       when state in [:draining, :failed], do: {:ok, :stopped, :confirmed_local}

  defp next(state, %{type: :cleanup_failed, cleanup_outcome: :unconfirmed})
       when state in [:draining, :failed], do: {:ok, :failed, :unconfirmed}

  defp next(_, _), do: failure(:invalid_transition)

  # Local custody and delivery can settle separately. A later diagnostic
  # cannot establish what happened at the device.
  defp reason(:effect_unknown, _), do: :effect_unknown
  defp reason(previous, current), do: current || previous

  defp reason?(reason), do: is_nil(reason) or reason in @reasons

  defp outcome?(%{state: state} = value) when state in [:admitted, :starting, :ready],
    do: is_nil(value.reason) and is_nil(value.cleanup_outcome)

  defp outcome?(%{state: :failed, cleanup_outcome: outcome}),
    do: outcome in [:pending, :confirmed_local, :unconfirmed]

  defp outcome?(%{state: :stopped, cleanup_outcome: outcome}), do: outcome == :confirmed_local
  defp outcome?(%{cleanup_outcome: outcome}), do: is_nil(outcome)
  defp label(nil), do: nil
  defp label(value), do: Atom.to_string(value)
  defp failure(code), do: {:error, Error.new(code, :construction, %{})}
end
