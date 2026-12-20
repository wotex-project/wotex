defmodule Wotex.BLE.Check.Provisioned.Access do
  @moduledoc false

  alias Wotex.BLE.Check.Provisioned.Deployment

  alias Wotex.Runtime.Implementation.{
    Admission,
    Descriptor,
    Inputs,
    InstanceKey,
    Lifecycle,
    Plan,
    Policy,
    Registration,
    Trust,
    Verification
  }

  @scope "isolated-bluez-check"
  @guardian "output/bin/wotex-ble-guardian"
  @enforcement %{
    "id" => "isolated.bluez.linux.aarch64.1",
    "trust" => "trusted",
    "guarantees" => ~w(deadline descendants immutable_deployment memory privileges)
  }

  @spec new!(map(), String.t(), pos_integer(), :allowed | :denied) :: map()
  def new!(approval, id, generation, bus \\ :allowed) do
    {:ok, context} = new(approval, id, generation, bus)
    context
  end

  @spec new(map(), String.t(), pos_integer(), :allowed | :denied) :: tuple()
  def new(approval, id, generation, bus \\ :allowed) do
    binding = observed(approval.deployment)
    descriptor = descriptor!(binding)
    true = descriptor.sha256 == approval.descriptor

    with {:ok, trust} <- trust(approval),
         inputs = inputs!(approval, binding, descriptor, trust),
         {:ok, admission} <- Admission.new(descriptor, inputs) do
      {:ok, context!(approval, id, generation, bus, inputs, admission)}
    end
  end

  defp context!(approval, id, generation, bus, inputs, admission) do
    {:ok, key} = InstanceKey.new(%{consumer_scope: @scope, instance_id: id, generation: generation})
    config = fixture(approval.workload, bus)

    validator = fn value, schema ->
      if schema["sha256"] == approval.workload_sha256 and
           (value === fixture(approval.workload, :allowed) or
              value === fixture(approval.workload, :denied)), do: :ok, else: :error
    end

    {:ok, plan} = Plan.new(admission, config, key, validator)
    {:ok, state} = Lifecycle.new(plan)

    %{
      plan: plan,
      state: state,
      # Revocation, session and stream epochs must outlive immutable route copies.
      permission: :atomics.new(3, []),
      inputs: inputs,
      approval: approval,
      owner: self(),
      key: key,
      identity: plan.sha256
    }
  end

  @spec refuse(map(), :revoked | :missing) :: :ok
  def refuse(context, why) do
    true = self() == context.owner
    :ok = :atomics.compare_exchange(context.permission, 1, 0, if(why == :revoked, do: 1, else: 2))
  end

  @spec current(map()) :: {:ok, Inputs.t()} | {:error, term()}
  def current(context) do
    inputs = context.inputs

    decision =
      case :atomics.get(context.permission, 1) do
        0 -> inputs.policy.value
        1 -> Map.put(inputs.policy.value, "security_status", "denied")
        2 -> Map.put(inputs.policy.value, "grants", [])
      end

    {:ok, policy} = Policy.new(decision)

    with {:ok, trust} <- trust(context.approval) do
      {:ok, %{inputs | trust: trust, policy: policy, now_ms: System.system_time(:millisecond)}}
    end
  end

  @spec check(map(), map()) :: :ok | {:error, term()}
  def check(context, deployment) do
    with :ok <- owner(context), {:ok, inputs} <- current(context) do
      observed = observed(deployment)

      handoff = %{
        instance_key: context.key,
        plan_sha256: context.identity,
        artifact: observed.artifact,
        entrypoint: observed.entrypoint,
        closure_sha256: deployment.assembly["closure_sha256"],
        deployment_evidence_sha256: deployment.evidence,
        enforcement: @enforcement
      }

      Plan.revalidate_native(context.plan, inputs, handoff)
    end
  end

  @spec reobserve(map()) :: {:ok, map()} | {:error, term()}
  def reobserve(context) do
    with :ok <- owner(context),
         {:ok, evidence} <- Deployment.verify(context.approval.deployment.pin),
         :ok <- check(context, evidence) do
      {:ok, evidence}
    end
  end

  defp owner(context) do
    if context.owner == self(), do: :ok, else: {:error, :invalid_owner}
  end

  defp fixture(workload, bus) do
    [allowed, denied] = workload["buses"]
    selected = if bus == :allowed, do: allowed, else: denied

    workload
    |> Map.take(~w(adapter address type ownership service characteristic path handle))
    |> Map.put("bus", selected)
  end

  defp observed(deployment) do
    record = deployment.assembly
    artifact = Map.take(record, ~w(package profile target build_identity payload_identity))
    true = Map.has_key?(deployment.members, @guardian)

    %{
      artifact: artifact,
      entrypoint: @guardian,
      deployment: %{"kind" => "native_payload", "identity" => artifact["payload_identity"]}
    }
  end

  defp descriptor!(binding) do
    %{"artifact" => nil, "entrypoint" => @guardian} =
      template = JSON.decode!(File.read!(Path.join(__DIR__, "descriptor-template.json")))

    bytes = JSON.encode!(%{template | "artifact" => binding.artifact})
    {:ok, descriptor} = Descriptor.decode(bytes)
    descriptor
  end

  defp trust(%{trust: :local_pin} = approval) do
    Trust.new(%{
      "schema" => "wotex.implementation-trust@1",
      "mode" => "local_pin",
      "approval_id" => approval.approved,
      "scope" => @scope,
      "descriptor_sha256" => approval.descriptor,
      "deployment" => observed(approval.deployment).deployment,
      "revision" => "local.1",
      "valid_until_ms" => approval.expiry,
      "update" => nil
    })
  end

  defp trust(%{trust: {:verified_update, verify}}) when is_function(verify, 0) do
    case verify.() do
      {:ok, %Trust{value: %{"mode" => "verified_update"}}} = accepted -> accepted
      {:error, _} = error -> error
      _ -> {:error, :trust_unavailable}
    end
  end

  defp trust(_), do: {:error, :trust_unavailable}

  defp inputs!(approval, binding, descriptor, trust) do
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
        "support" => d["support"],
        "requires" => [],
        "permissions" => d["permissions"],
        "configuration_schema" => d["configuration_schema"],
        "state" => d["state"],
        "enforcement" => @enforcement,
        "limits" => d["limits"],
        "codec_contract" => nil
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
        "grants" => d["permissions"],
        "limits" => d["limits"],
        "enforcement" => @enforcement,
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
        "verifier_id" => "isolated.bluez.install",
        "verifier_revision" => "1.0.0"
      })

    receipt
  end
end
