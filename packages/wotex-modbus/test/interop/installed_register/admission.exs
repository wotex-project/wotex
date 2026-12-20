defmodule Wotex.Modbus.Check.RegisterAdmission do
  @moduledoc false

  alias Wotex.Modbus.RegisterCodec

  alias Wotex.Runtime.Implementation.{
    Admission,
    Descriptor,
    Inputs,
    InstanceKey,
    Plan,
    Policy,
    Registration,
    Trust,
    Verification
  }

  @scope "isolated-register-check"
  @limits %{
    "startup_ms" => 5000,
    "request_ms" => 1000,
    "shutdown_ms" => 1000,
    "inflight" => 1,
    "queued" => 0,
    "frame_bytes" => 131_072,
    "queue_bytes" => 262_144,
    "stderr_bytes" => 0,
    "memory_bytes" => 67_108_864
  }
  @enforcement %{
    "id" => "isolated.register.linux.aarch64.1",
    "trust" => "trusted",
    "guarantees" => ~w(deadline descendants immutable_deployment memory privileges)
  }

  @spec new!(map(), :cpp | :rust | :beam, map(), String.t(), pos_integer()) :: map()
  def new!(approval, selection, configuration, id, generation) do
    binding = observed(approval, selection)
    descriptor = descriptor!(binding)

    if selection != :beam do
      true = descriptor.sha256 == Map.fetch!(approval.descriptors, Atom.to_string(selection))
    end

    inputs = inputs!(approval, binding, descriptor)
    {:ok, admission} = Admission.new(descriptor, inputs)
    {:ok, key} = InstanceKey.new(%{consumer_scope: @scope, instance_id: id, generation: generation})
    {:ok, plan} = Plan.new(admission, configuration, key, &RegisterCodec.validate_configuration/2)
    permission = :atomics.new(1, [])

    current = fn ->
      policy =
        if :atomics.get(permission, 1) == 0 do
          inputs.policy
        else
          {:ok, denied} = Policy.new(Map.put(inputs.policy.value, "security_status", "denied"))
          denied
        end

      %{inputs | now_ms: System.system_time(:millisecond), policy: policy}
    end

    %{
      plan: plan,
      current: current,
      permission: permission,
      binding: binding,
      approval: approval,
      selection: selection
    }
  end

  @spec observed(map(), :cpp | :rust | :beam) :: map()
  def observed(approval, :beam) do
    %{
      artifact: nil,
      entrypoint: nil,
      deployment: %{"kind" => "beam_release", "identity" => approval.beam},
      enforcement: %{"id" => "installed.beam.1", "trust" => "trusted", "guarantees" => ["deadline"]},
      limits:
        Map.merge(@limits, %{
          "startup_ms" => 0,
          "frame_bytes" => 0,
          "queue_bytes" => 0,
          "memory_bytes" => 0
        }),
      binding: "beam-codec"
    }
  end

  def observed(approval, selected) when selected in [:cpp, :rust] do
    record = approval.deployment.assembly
    artifact = Map.take(record, ~w(package profile target build_identity payload_identity))
    name = if selected == :cpp, do: "register-cpp", else: "register-rust"
    true = Map.has_key?(approval.deployment.members, name)

    %{
      artifact: artifact,
      entrypoint: name,
      deployment: %{"kind" => "native_payload", "identity" => artifact["payload_identity"]},
      enforcement: @enforcement,
      limits: @limits,
      binding: "process-codec"
    }
  end

  defp descriptor!(binding) do
    value = %{
      "schema" => "wotex.implementation@1",
      "id" => "wotex.modbus.register-decimal",
      "version" => "1.0.0",
      "kind" => "codec",
      "api" => %{"id" => "wotex.codec", "version" => "1.0.0"},
      "binding" => %{"id" => binding.binding, "version" => "1.0.0"},
      "artifact" => binding.artifact,
      "entrypoint" => binding.entrypoint,
      "support" => [],
      "requires" => [],
      "configuration_schema" => RegisterCodec.configuration_schema(),
      "permissions" => [],
      "state" => %{
        "scope" => "stateless",
        "continuity" => "none",
        "update_mode" => "message_boundary",
        "format" => nil
      },
      "limits" => binding.limits,
      "extensions" => %{}
    }

    {:ok, descriptor} = Descriptor.decode(JSON.encode!(value))
    descriptor
  end

  defp inputs!(approval, binding, descriptor) do
    d = descriptor.value
    deploy = binding.deployment
    target = approval.deployment.assembly["target"]

    {:ok, registration} =
      Registration.new(%{
        "schema" => "wotex.implementation-registration@1",
        "id" => d["id"],
        "kind" => d["kind"],
        "descriptor_sha256" => descriptor.sha256,
        "deployment" => deploy,
        "apis" => [d["api"]],
        "bindings" => [d["binding"]],
        "support" => [],
        "requires" => [],
        "permissions" => [],
        "configuration_schema" => RegisterCodec.configuration_schema(),
        "state" => d["state"],
        "enforcement" => binding.enforcement,
        "limits" => binding.limits,
        "codec_contract" => RegisterCodec.contract()
      })

    {:ok, trust} =
      Trust.new(%{
        "schema" => "wotex.implementation-trust@1",
        "mode" => "local_pin",
        "approval_id" => approval.approved,
        "scope" => @scope,
        "descriptor_sha256" => descriptor.sha256,
        "deployment" => deploy,
        "revision" => "local.1",
        "valid_until_ms" => approval.expiry,
        "update" => nil
      })

    {:ok, policy} =
      Policy.new(%{
        "schema" => "wotex.implementation-policy@1",
        "scope" => @scope,
        "target" => target,
        "descriptor_sha256" => descriptor.sha256,
        "deployment" => deploy,
        "revision" => "isolated.1",
        "valid_until_ms" => approval.expiry,
        "grants" => [],
        "limits" => binding.limits,
        "enforcement" => binding.enforcement,
        "security_status" => "allowed",
        "security_revision" => approval.approved
      })

    {:ok, inputs} =
      Inputs.new(%{
        registrations: %{d["id"] => registration},
        verification: verification!(approval, binding.artifact, descriptor.sha256),
        trust: trust,
        policy: policy,
        target: target,
        apis: [d["api"]],
        bindings: [d["binding"]],
        now_ms: System.system_time(:millisecond),
        scope: @scope
      })

    inputs
  end

  defp verification!(_, nil, _), do: nil

  defp verification!(approval, artifact, sha) do
    evidence = approval.deployment

    {:ok, receipt} =
      Verification.new(%{
        "schema" => "wotex.implementation-verification@1",
        "descriptor_sha256" => sha,
        "artifact" => artifact,
        "native_descriptor_schema" => "wotex.native-artifact-descriptor@2",
        "payload_manifest_schema" => "wotex.native-payload-manifest@1",
        "artifact_format" => "wotex.native-artifact@1",
        "closure_sha256" => evidence.assembly["closure_sha256"],
        "deployment_evidence_sha256" => evidence.evidence,
        "legal_sha256" => evidence.members["notices.json"],
        "sbom_sha256" => evidence.members["components.json"],
        "advisory_receipt_sha256" => approval.approved,
        "security_exception" => nil,
        "verified_at_ms" => approval.verified_at,
        "verifier_id" => "isolated.register.install",
        "verifier_revision" => "1.0.0"
      })

    receipt
  end
end
