defmodule Wotex.Runtime.ImplementationLifecycleTest do
  @moduledoc false

  use ExUnit.Case, async: true
  alias Wotex.Runtime.Implementation.{Admission, Error, Lifecycle, Plan, Policy, Registration}
  alias Wotex.Runtime.TestSupport.ImplementationFactory, as: F

  test "a message boundary switch requires two ready, correlated and current plans" do
    inputs = F.inputs()
    old = F.plan()
    candidate = successor(old, F.key(2))
    {:ok, admitted} = Lifecycle.new(candidate)
    {:ok, previous} = Lifecycle.new(old)
    ready = step(step(previous, :start), :ready)
    starting = step(admitted, :start)
    next = step(starting, :ready)

    for rejected <- [admitted, starting, step(next, :drain), step(next, :failure)] do
      assert {:error, %Error{code: :instance_not_ready}} =
               Lifecycle.replace({ready, old}, {rejected, candidate}, inputs)
    end

    {:ok, denied} = Policy.new(Map.put(inputs.policy.value, "security_status", "denied"))

    assert {:error, %Error{code: :security_denied}} =
             Lifecycle.replace({ready, old}, {next, candidate}, %{inputs | policy: denied})

    assert {:ok, draining, ^next} = Lifecycle.replace({ready, old}, {next, candidate}, inputs)
    assert draining == step(ready, :drain)

    assert {:error, %Error{code: :instance_not_ready}} =
             Lifecycle.replace({draining, old}, {next, candidate}, inputs)

    for pair <- [{ready, old}, {ready, candidate}, {next, old}] do
      assert {:error, %Error{code: :stale_generation}} =
               Lifecycle.replace({ready, old}, pair, inputs)
    end

    assert {:error, %Error{code: :stale_generation}} =
             Lifecycle.replace({next, candidate}, {ready, old}, inputs)
  end

  test "a change of instance, admission or codec contract cannot use the old route" do
    old = F.plan()
    inputs = F.inputs()
    candidate = successor(old, F.key(2))
    ready = ready_pair(old)
    {next, _} = ready_pair(candidate)
    foreign = successor(old, %{F.key(2) | instance_id: "other"})

    assert {:error, %Error{code: :invalid_instance}} =
             Lifecycle.replace(ready, ready_pair(foreign), inputs)

    assert {:error, %Error{code: :identity_mismatch}} =
             Lifecycle.replace(ready, {%{next | admission_sha256: F.hash("f")}, candidate}, inputs)

    for value <- [
          nil,
          {next, nil},
          {%{next | reason: :effect_unknown}, candidate},
          {next, %{candidate | configuration: %{"other" => 1}}}
        ] do
      assert {:error, %Error{}} = Lifecycle.replace(ready, value, inputs)
      assert {:error, %Error{}} = Lifecycle.replace(value, ready, inputs)
    end

    descriptor = old.admission.descriptor
    changed = put_in(F.registration_map(descriptor), ["codec_contract", "sha256"], F.hash("f"))
    {:ok, registration} = Registration.new(changed)
    current = %{inputs | registrations: %{descriptor.value["id"] => registration}}
    {:ok, new_admission} = Admission.new(descriptor, current)
    different = successor(%{old | admission: new_admission}, F.key(2))

    assert {:error, %Error{code: :state_incompatible}} =
             Lifecycle.replace(ready, ready_pair(different), current)
  end

  test "exclusive reopen preserves effect uncertainty and cannot bypass cleanup or ready" do
    {plan, inputs} = exclusive("store.1", 1)
    {ready, _} = ready_pair(plan)
    candidate = successor(plan, F.key(3))
    {:ok, admitted} = Lifecycle.new(candidate)

    {:ok, uncertain} =
      Lifecycle.transition(ready, %{event(ready, :failure) | reason: :effect_unknown})

    failed = cleanup(uncertain, :cleanup_failed, :cleanup_unconfirmed)

    for previous <- [ready, step(ready, :drain), failed] do
      assert {:error, %Error{code: :cleanup_unconfirmed}} =
               Lifecycle.replace({previous, plan}, {admitted, candidate}, inputs)
    end

    stopped = step(failed, :cleanup_confirmed)

    assert {:error, %Error{code: :instance_not_ready}} =
             Lifecycle.replace({stopped, plan}, ready_pair(candidate), inputs)

    {other, unsupported} = exclusive("store.2", 2)
    {:ok, incompatible} = Lifecycle.new(other)

    assert {:error, %Error{code: :state_incompatible}} =
             Lifecycle.replace({stopped, plan}, {incompatible, other}, unsupported)

    assert {:ok, ^stopped, starting} =
             Lifecycle.replace({stopped, plan}, {admitted, candidate}, inputs)

    assert stopped.reason == :effect_unknown
    assert starting == step(admitted, :start)
    assert step(starting, :ready).instance_key == F.key(3)
  end

  test "a stateless declaration cannot switch a store user in place" do
    {owner, _} = exclusive("store.1", 1)
    store = %{"kind" => "store", "resource" => "local", "operations" => ["read"]}
    stateless = F.descriptor_map()["state"]

    for state <- [stateless, Map.put(stateless, "continuity", "explicit_loss")] do
      descriptor =
        F.descriptor(%{
          owner.admission.descriptor.value
          | "state" => state,
            "permissions" => [store]
        })

      inputs = F.inputs(descriptor)
      {:ok, admission} = Admission.new(descriptor, inputs)
      {:ok, old} = Plan.new(admission, %{}, F.key(), fn _, _ -> :ok end)
      next = successor(old, F.key(2))

      assert {:error, %Error{code: :state_incompatible}} =
               Lifecycle.replace(ready_pair(old), ready_pair(next), inputs)
    end
  end

  defp exclusive(format, generation) do
    descriptor =
      F.descriptor(
        Map.merge(F.descriptor_map(), %{
          "kind" => "beam_adapter",
          "binding" => %{"id" => "local", "version" => "1.0.0"},
          "support" => [
            %{
              "direction" => "consumed",
              "scheme" => "local",
              "operation" => "readproperty",
              "media_type" => "application/json",
              "security_scheme" => "nosec"
            }
          ],
          "state" => %{
            "scope" => "consumer_instance",
            "continuity" => "explicit_loss",
            "update_mode" => "stop_reopen",
            "format" => format
          }
        })
      )

    inputs = F.inputs(descriptor)
    {:ok, admission} = Admission.new(descriptor, inputs)
    {:ok, plan} = Plan.new(admission, %{}, F.key(generation), fn _, _ -> :ok end)
    {plan, inputs}
  end

  defp successor(prior, key) do
    {:ok, plan} = Plan.new(prior.admission, prior.configuration, key, fn _, _ -> :ok end)
    plan
  end

  defp ready_pair(plan) do
    {:ok, admitted} = Lifecycle.new(plan)
    {step(step(admitted, :start), :ready), plan}
  end

  test "public lifecycle traverses startup, drain and verified cleanup, with no restart" do
    {:ok, admitted} = Lifecycle.new(F.plan())
    assert admitted.state == :admitted
    starting = step(admitted, :start)
    ready = step(starting, :ready)
    draining = step(ready, :drain)
    stopped = step(draining, :cleanup_confirmed)
    assert stopped.state == :stopped
    assert stopped.cleanup_outcome == :confirmed_local

    assert Lifecycle.to_map(stopped) == %{
             "instance_key" => %{
               "consumer_scope" => "consumer",
               "instance_id" => "codec.1",
               "generation" => 1
             },
             "admission_sha256" => admitted.admission_sha256,
             "state" => "stopped",
             "reason" => nil,
             "cleanup_outcome" => "confirmed_local"
           }

    assert {:error, %Error{code: :invalid_transition}} =
             Lifecycle.transition(stopped, event(stopped, :start))

    assert {:error, %Error{}} = Lifecycle.new(%{F.plan() | instance_key: F.key(2)})
  end

  test "failed admission revalidation rejects only the candidate, before startup" do
    plan = F.plan()
    {:ok, admitted} = Lifecycle.new(plan)
    inputs = F.inputs(plan.admission.descriptor)
    {:ok, policy} = Policy.new(Map.put(inputs.policy.value, "security_status", "denied"))

    assert {:error, %Error{code: :security_denied} = error} =
             Admission.revalidate(plan.admission, %{inputs | policy: policy})

    rejection = %{event(admitted, :revalidation_failed) | reason: error.code}
    assert {:ok, rejected} = Lifecycle.transition(admitted, rejection)
    assert rejected.state == :rejected

    for code <- [:invalid_instance, :stale_generation] do
      assert {:ok, %{state: :rejected, reason: ^code}} =
               Lifecycle.transition(admitted, %{rejection | reason: code})
    end

    assert rejected.cleanup_outcome == nil
    assert Lifecycle.to_map(rejected)["reason"] == "security_denied"

    assert {:error, %Error{code: :invalid_transition}} =
             Lifecycle.transition(rejected, event(rejected, :start))

    assert {:error, %Error{code: :stale_generation}} =
             Lifecycle.transition(admitted, %{rejection | instance_key: F.key(2)})

    for bad <- [
          %{reason: nil},
          %{reason: :owner_lost},
          %{reason: :effect_unknown},
          %{reason: "secret-canary"},
          %{cleanup_outcome: :pending}
        ] do
      assert {:error, %Error{code: :invalid_transition} = invalid} =
               Lifecycle.transition(admitted, Map.merge(rejection, bad))

      refute inspect(invalid) =~ "secret-canary"
    end
  end

  test "the complete state/event matrix implements only the specified transitions" do
    {:ok, admitted} = Lifecycle.new(F.plan())
    starting = step(admitted, :start)
    ready = step(starting, :ready)
    draining = step(ready, :drain)
    failed = step(ready, :failure)
    stopped = step(draining, :cleanup_confirmed)
    rejected = step(admitted, :revoke)

    matrix = %{
      admitted: %{
        start: :starting,
        revoke: :rejected,
        expire: :rejected,
        revalidation_failed: :rejected
      },
      starting: %{
        ready: :ready,
        cancel: :draining,
        revoke: :draining,
        expire: :failed,
        failure: :failed,
        owner_lost: :failed,
        transport_lost: :failed
      },
      ready: %{
        drain: :draining,
        revoke: :draining,
        expire: :draining,
        failure: :failed,
        owner_lost: :failed,
        transport_lost: :failed
      },
      draining: %{
        failure: :failed,
        owner_lost: :failed,
        transport_lost: :failed,
        cleanup_confirmed: :stopped,
        cleanup_failed: :failed
      },
      failed: %{cleanup_confirmed: :stopped, cleanup_failed: :failed},
      stopped: %{},
      rejected: %{}
    }

    types =
      ~w(start ready drain cancel revoke expire revalidation_failed failure owner_lost transport_lost cleanup_confirmed cleanup_failed)a

    for lifecycle <- [admitted, starting, ready, draining, failed, stopped, rejected],
        type <- types do
      case Map.fetch(matrix[lifecycle.state], type) do
        {:ok, state} ->
          assert {:ok, next} = Lifecycle.transition(lifecycle, event(lifecycle, type))
          assert next.state == state
          assert :ok = Lifecycle.validate(next)

        :error ->
          assert {:error, %Error{code: :invalid_transition}} =
                   Lifecycle.transition(lifecycle, event(lifecycle, type))
      end
    end
  end

  test "uncertain effect survives cleanup failure and never becomes retryable" do
    {:ok, value} = Lifecycle.new(F.plan())

    ready =
      value
      |> step(:start)
      |> step(:ready)

    e = %{event(ready, :failure) | reason: :effect_unknown}
    {:ok, failed} = Lifecycle.transition(ready, e)
    assert failed.cleanup_outcome == :pending
    unconfirmed = step(failed, :cleanup_failed)
    assert unconfirmed.state == :failed and unconfirmed.reason == :effect_unknown
    assert unconfirmed.cleanup_outcome == :unconfirmed
    stopped = step(unconfirmed, :cleanup_confirmed)
    assert stopped.reason == :effect_unknown

    assert Wotex.Runtime.Retry.decision(:invokeaction, :permanent,
             idempotent?: true,
             max_attempts: 3
           ) == :stop
  end

  test "identity, forged structs and every wrong event field fail before transition" do
    {:ok, value} = Lifecycle.new(F.plan())

    assert {:error, %Error{code: :stale_generation}} =
             Lifecycle.transition(value, %{event(value, :start) | instance_key: F.key(2)})

    wrong = %{F.key() | consumer_scope: "other"}

    assert {:error, %Error{code: :invalid_instance}} =
             Lifecycle.transition(value, %{event(value, :start) | instance_key: wrong})

    for key <- Map.keys(event(value, :start)) do
      assert {:error, %Error{}} = Lifecycle.transition(value, Map.delete(event(value, :start), key))
    end

    for bad <- [
          %{type: :foreign},
          %{reason: "secret-canary"},
          %{cleanup_outcome: :confirmed_local},
          %{instance_key: nil},
          %{extra: "secret-canary"}
        ] do
      assert {:error, %Error{} = error} =
               Lifecycle.transition(value, Map.merge(event(value, :start), bad))

      refute inspect(error) =~ "secret-canary"
    end

    for forged <- [
          nil,
          %{__struct__: Lifecycle},
          %{value | state: :foreign},
          %{value | reason: :invalid_input},
          %{value | cleanup_outcome: :confirmed_local}
        ] do
      assert {:error, %Error{}} = Lifecycle.to_map(forged)
      assert {:error, %Error{}} = Lifecycle.transition(forged, event(value, :start))
    end

    assert {:error, %Error{}} = Lifecycle.new(nil)
    assert {:error, %Error{}} = Lifecycle.transition(value, nil)

    ready =
      value
      |> step(:start)
      |> step(:ready)

    assert {:error, %Error{}} = Lifecycle.transition(ready, %{event(ready, :failure) | reason: nil})

    assert {:error, %Error{}} =
             Lifecycle.transition(ready, %{event(ready, :failure) | cleanup_outcome: nil})
  end

  test "a later diagnostic cannot overwrite an uncertain effect during loss or cleanup" do
    {:ok, admitted} = Lifecycle.new(F.plan())
    ready = step(step(admitted, :start), :ready)

    for {state, type} <- [{ready, :failure}, {step(ready, :drain), :transport_lost}] do
      {:ok, failed} = Lifecycle.transition(state, %{event(state, type) | reason: :effect_unknown})

      for diagnostic <- [:owner_lost, :session_lost, :deadline_exceeded, :cleanup_unconfirmed] do
        unconfirmed = cleanup(failed, :cleanup_failed, diagnostic)
        assert unconfirmed.state == :failed
        assert unconfirmed.cleanup_outcome == :unconfirmed

        for previous <- [failed, unconfirmed] do
          stopped = cleanup(previous, :cleanup_confirmed, diagnostic)
          assert stopped.state == :stopped
          assert stopped.cleanup_outcome == :confirmed_local
          assert Lifecycle.to_map(stopped)["reason"] == "effect_unknown"
        end
      end
    end

    {:ok, draining} =
      Lifecycle.transition(ready, %{event(ready, :revoke) | reason: :effect_unknown})

    assert step(draining, :owner_lost).reason == :effect_unknown
    assert step(draining, :transport_lost).reason == :effect_unknown
  end

  test "unreachable reasons cannot travel through admitted, starting or ready states" do
    {:ok, admitted} = Lifecycle.new(F.plan())
    starting = step(admitted, :start)

    ready = step(starting, :ready)

    for {state, type} <- [{admitted, :start}, {starting, :ready}, {ready, :drain}] do
      forged = %{state | reason: :session_lost}
      assert {:error, %Error{code: :invalid_instance}} = Lifecycle.to_map(forged)

      assert {:error, %Error{code: :invalid_instance}} =
               Lifecycle.transition(forged, event(state, type))
    end
  end

  defp cleanup(previous, type, diagnostic) do
    event = %{event(previous, type) | reason: diagnostic}
    assert {:ok, %{reason: :effect_unknown} = next} = Lifecycle.transition(previous, event)
    next
  end

  defp event(lifecycle, type) do
    {reason, cleanup} =
      case type do
        :revalidation_failed -> {:stale_admission, nil}
        type when type in [:failure, :owner_lost, :transport_lost] -> {:session_lost, :pending}
        :cleanup_confirmed -> {nil, :confirmed_local}
        :cleanup_failed -> {nil, :unconfirmed}
        _ -> {nil, nil}
      end

    %{type: type, instance_key: lifecycle.instance_key, reason: reason, cleanup_outcome: cleanup}
  end

  defp step(lifecycle, type) do
    {:ok, next} = Lifecycle.transition(lifecycle, event(lifecycle, type))
    next
  end
end
