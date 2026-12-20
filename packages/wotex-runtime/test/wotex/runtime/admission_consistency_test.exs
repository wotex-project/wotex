defmodule Wotex.Runtime.AdmissionConsistencyTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Runtime.Implementation.{
    Admission,
    Error,
    JSON,
    Plan,
    Policy,
    Registration,
    Verification
  }

  alias Wotex.Runtime.TestSupport.ImplementationFactory, as: F

  describe "native activation" do
    setup do
      descriptor = F.descriptor(F.native_map())

      {:ok, receipt} =
        Verification.new(Map.put(F.verification_map(descriptor), "closure_sha256", F.hash("1")))

      inputs = %{F.inputs(descriptor) | verification: receipt}
      {:ok, admission} = Admission.new(descriptor, inputs)
      {:ok, plan} = Plan.new(admission, %{}, F.key(), fn _, _ -> :ok end)

      observed = %{
        plan_sha256: plan.sha256,
        instance_key: F.key(),
        artifact: F.native_map()["artifact"],
        entrypoint: "bin/codec",
        closure_sha256: F.hash("1"),
        deployment_evidence_sha256: F.hash(),
        enforcement: F.enforcement(descriptor)
      }

      {:ok, plan: plan, inputs: inputs, observed: observed}
    end

    test "only the pinned instance, executable and complete closure pass", ctx do
      %{plan: plan, inputs: inputs, observed: observed} = ctx
      assert :ok = Plan.revalidate_native(plan, %{inputs | now_ms: 101}, observed)

      for {code, replacement} <- [
            {:invalid_instance, %{observed | instance_key: nil}},
            {:invalid_instance, %{observed | instance_key: %{F.key() | consumer_scope: "other"}}},
            {:invalid_instance, %{observed | instance_key: %{F.key() | instance_id: "other"}}},
            {:invalid_instance, %{observed | instance_key: %{F.key() | generation: 1.0}}},
            {:stale_generation, %{observed | instance_key: F.key(2)}},
            {:identity_mismatch, %{observed | plan_sha256: F.hash("f")}},
            {:artifact_unverified, %{observed | entrypoint: "secret-canary"}},
            {:artifact_unverified, %{observed | closure_sha256: F.hash("f")}},
            {:deployment_mutable, %{observed | deployment_evidence_sha256: F.hash("f")}},
            {:enforcement_unavailable, %{observed | enforcement: nil}}
          ] do
        assert {:error, %Error{code: ^code, phase: :execution} = error} =
                 Plan.revalidate_native(plan, inputs, replacement)

        refute inspect(error) =~ "secret-canary"
      end

      {:ok, changed_plan} =
        Plan.new(plan.admission, %{"format" => 1}, F.key(), fn _, _ -> :ok end)

      assert {:error, %Error{code: :identity_mismatch}} =
               Plan.revalidate_native(changed_plan, inputs, observed)

      for field <- Map.keys(observed.artifact) do
        changed = put_in(observed, [:artifact, field], "secret-canary")

        assert {:error, %Error{code: :artifact_unverified}} =
                 Plan.revalidate_native(plan, inputs, changed)
      end

      for changed <- [
            nil,
            Map.put(observed, :path, "secret-canary")
            | Enum.map(Map.keys(observed), &Map.delete(observed, &1))
          ] do
        assert {:error, %Error{code: :invalid_admission_inputs}} =
                 Plan.revalidate_native(plan, inputs, changed)
      end
    end

    test "rechecks the plan and all current decisions before matching observations", ctx do
      %{plan: plan, inputs: inputs, observed: observed} = ctx

      assert {:error, %Error{code: :invalid_configuration}} =
               Plan.revalidate_native(%{plan | configuration: %{"other" => 1}}, inputs, observed)

      assert {:error, %Error{code: :incompatible_binding}} =
               Plan.revalidate_native(F.plan(), F.inputs(), observed)

      {:ok, denied} = Policy.new(Map.put(inputs.policy.value, "security_status", "denied"))

      assert {:error, %Error{code: :security_denied}} =
               Plan.revalidate_native(plan, %{inputs | policy: denied}, nil)

      {:ok, changed} =
        Verification.new(Map.put(inputs.verification.value, "closure_sha256", F.hash("f")))

      assert {:error, %Error{code: :stale_admission}} =
               Plan.revalidate_native(plan, %{inputs | verification: changed}, %{
                 observed
                 | closure_sha256: F.hash("f")
               })

      {:ok, narrowed} =
        Policy.new(
          put_in(inputs.policy.value, ["enforcement", "guarantees"], ["immutable_deployment"])
        )

      current = %{inputs | policy: narrowed}
      {:ok, admission} = Admission.new(plan.admission.descriptor, current)
      {:ok, other} = Plan.new(admission, %{}, F.key(), fn _, _ -> :ok end)

      assert {:error, %Error{code: :enforcement_unavailable}} =
               Plan.revalidate_native(other, current, %{observed | plan_sha256: other.sha256})
    end
  end

  test "a recomputed identity cannot make an impossible observation time or native limit valid" do
    d = F.descriptor(F.native_map())
    {:ok, original} = Admission.new(d, F.inputs(d))

    for horizon <- [0, original.value["admitted_at_ms"]] do
      original
      |> rebuild(Map.put(original.value, "valid_until_ms", horizon))
      |> reject_plan()
    end

    for key <- ~w(startup_ms request_ms shutdown_ms inflight frame_bytes queue_bytes memory_bytes) do
      original
      |> rebuild(put_in(original.value, ["limits", key], 0))
      |> reject_plan()
    end

    original
    |> rebuild(Map.put(original.value, "target", "unregistered.target"))
    |> reject_plan()
  end

  test "a rehashed registration must still cover the descriptor before validating configuration" do
    d = F.descriptor(Map.put(F.descriptor_map(), "requires", ["exact.json"]))
    {:ok, original} = Admission.new(d, F.inputs(d))
    registration = original.registration.value

    for changed <- [
          Map.put(registration, "requires", []),
          Map.put(registration, "apis", [%{"id" => "other", "version" => "1.0.0"}]),
          Map.put(registration, "bindings", [%{"id" => "other", "version" => "1.0.0"}]),
          put_in(registration, ["configuration_schema", "sha256"], F.hash("f")),
          put_in(registration, ["enforcement", "trust"], "untrusted"),
          put_in(registration, ["deployment", "kind"], "native_payload")
        ] do
      reject_registration(original, changed)
    end
  end

  test "native deployment and enforcement must agree with the retained artifact" do
    d = F.descriptor(F.native_map())
    {:ok, original} = Admission.new(d, F.inputs(d))
    registration = original.registration.value

    for changed <- [
          put_in(registration, ["deployment", "identity"], F.hash("f")),
          put_in(registration, ["enforcement", "guarantees"], ["memory"]),
          put_in(registration, ["enforcement", "trust"], "untrusted")
        ] do
      reject_registration(original, changed)
    end
  end

  defp reject_registration(original, changed) do
    {:ok, replacement} = Registration.new(changed)

    value =
      Map.merge(original.value, %{
        "registration_sha256" => replacement.sha256,
        "deployment" => replacement.value["deployment"]
      })

    %{original | registration: replacement}
    |> rebuild(value)
    |> reject_plan()
  end

  defp rebuild(admission, value) do
    {:ok, digest} = JSON.digest(value)
    %{admission | value: value, sha256: digest}
  end

  defp reject_plan(admission) do
    validator = fn _, _ ->
      send(self(), :schema_call)
      :ok
    end

    assert {:error, %Error{code: :invalid_admission_inputs, phase: :construction}} =
             Plan.new(admission, %{}, F.key(), validator)

    refute_received :schema_call

    assert {:error, %Error{code: :invalid_admission_inputs}} =
             Admission.revalidate(admission, F.inputs(admission.descriptor))
  end
end
