defmodule Wotex.Runtime.AdmissionConsistencyTest do
  @moduledoc false

  use ExUnit.Case, async: true
  alias Wotex.Runtime.Implementation.{Admission, Error, JSON, Plan, Registration}
  alias Wotex.Runtime.TestSupport.ImplementationFactory, as: F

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
