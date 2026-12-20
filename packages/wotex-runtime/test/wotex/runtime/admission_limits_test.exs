defmodule Wotex.Runtime.AdmissionLimitsTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Runtime.Implementation.{
    Admission,
    Descriptor,
    Error,
    Inputs,
    Policy,
    Registration,
    Trust
  }

  alias Wotex.Runtime.TestSupport.ImplementationFactory, as: F

  @maxima %{
    "startup_ms" => 60_000,
    "request_ms" => 60_000,
    "shutdown_ms" => 10_000,
    "inflight" => 32,
    "queued" => 64,
    "frame_bytes" => 131_072,
    "queue_bytes" => 1_048_576,
    "stderr_bytes" => 8192,
    "memory_bytes" => 1_073_741_824
  }

  @last_ms 9_007_199_254_740_991

  test "each native capacity is bounded independently in all three decisions" do
    template = Map.put(F.native_map(), "limits", @maxima)
    descriptor = F.descriptor(template)
    registration = F.registration_map(descriptor)
    policy = F.policy_map(descriptor)
    current = F.inputs(descriptor)
    assert {:ok, admitted} = Admission.new(descriptor, current)
    assert admitted.value["limits"] == @maxima

    for {field, ceiling} <- @maxima do
      for bad <- [-1, ceiling + 1] do
        refuse(put_in(template, ["limits", field], bad))
        assert {:error, %Error{}} = Registration.new(put_in(registration, ["limits", field], bad))
        assert {:error, %Error{}} = Policy.new(put_in(policy, ["limits", field], bad))
      end

      for {binding, grant} <- [
            {ceiling - 1, ceiling},
            {ceiling, ceiling - 1},
            {ceiling - 2, ceiling - 1}
          ] do
        inputs = restrict(current, descriptor, field, binding, grant)
        assert {:ok, narrowed} = Admission.new(descriptor, inputs)
        assert narrowed.value["limits"] == Map.put(@maxima, field, min(binding, grant))
        assert {:error, %Error{code: :stale_admission}} = Admission.revalidate(admitted, inputs)
      end

      zero = put_in(template, ["limits", field], 0)

      if field in ~w(queued stderr_bytes) do
        assert {:ok, _} = Descriptor.decode(Jason.encode!(zero))

        assert {:ok, narrowed} =
                 Admission.new(descriptor, restrict(current, descriptor, field, 0, 0))

        assert narrowed.value["limits"][field] == 0
      else
        refuse(zero)

        for {binding, grant} <- [{0, ceiling}, {ceiling, 0}] do
          assert {:error, %Error{code: :enforcement_unavailable}} =
                   Admission.new(descriptor, restrict(current, descriptor, field, binding, grant))
        end
      end
    end
  end

  test "field sizes count bytes and preserve the complete admitted identity" do
    token = String.duplicate("a", 128)
    version = "1.2.3+" <> String.duplicate("x", 58)
    path = String.duplicate("a/", 15) <> String.duplicate("ø", 113)

    cell =
      Map.merge(cell(1), %{
        "scheme" => String.duplicate("a", 32),
        "media_type" => "x/" <> String.duplicate("x", 126),
        "security_scheme" => token
      })

    template =
      F.native_map()
      |> Map.merge(%{
        "id" => token,
        "version" => version,
        "entrypoint" => path,
        "support" => [cell]
      })
      |> put_in(["api", "id"], token)
      |> put_in(["binding", "version"], version)
      |> put_in(["configuration_schema", "id"], token)

    original = F.descriptor(template)
    assert Descriptor.to_map(original) == template

    for key <- [
          ["id"],
          ["version"],
          ["entrypoint"],
          ["api", "id"],
          ["binding", "version"],
          ["configuration_schema", "id"],
          ["support", Access.at(0), "scheme"],
          ["support", Access.at(0), "media_type"],
          ["support", Access.at(0), "security_scheme"]
        ] do
      refuse(update_in(template, key, &(&1 <> "b")))
      changed = update_in(template, key, &String.replace_suffix(&1, String.last(&1), "b"))
      assert F.descriptor(changed).sha256 != original.sha256
    end

    refuse(Map.put(template, "entrypoint", String.duplicate("a/", 16) <> "x"))
  end

  test "collection ceilings and duplicate members are checked before granting anything" do
    template = adapter()
    descriptor = F.descriptor(template)
    assert {:ok, admitted} = Admission.new(descriptor, F.inputs(descriptor))
    assert admitted.value["permissions"] == template["permissions"]

    for key <- ~w(support requires permissions) do
      refuse(Map.update!(template, key, &duplicate_first/1))
      refuse(Map.update!(template, key, &[extra(key) | &1]))
    end

    refuse(put_in(template, ["extensions", "lab:extra"], true))
    ops = ["permissions", Access.at(0), "operations"]
    refuse(update_in(template, ops, &["extra" | &1]))
    refuse(update_in(template, ops, &duplicate_first/1))
    refuse(put_in(template, ops, []))

    for update <- [
          &Map.put(&1, "resource", "other"),
          &Map.put(&1, "kind", "device"),
          &Map.update!(&1, "operations", fn [_ | rest] -> rest end)
        ] do
      policy = F.policy_map(descriptor)
      {:ok, denied} = Policy.new(update_in(policy, ["grants", Access.at(0)], update))

      assert {:error, %Error{code: :permission_denied}} =
               Admission.new(descriptor, %{F.inputs(descriptor) | policy: denied})
    end
  end

  test "registration selection binds each id and the independently supplied host tuples" do
    descriptor = F.descriptor()
    base = Map.from_struct(F.inputs(descriptor))

    more =
      Map.new(1..63, fn index ->
        id = "alternate.#{index}"
        d = F.descriptor(Map.put(descriptor.value, "id", id))
        {:ok, registration} = Registration.new(F.registration_map(d))
        {id, registration}
      end)

    inputs = %{
      base
      | registrations: Map.merge(base.registrations, more),
        apis: tuples(hd(base.apis)),
        bindings: tuples(hd(base.bindings)),
        now_ms: @last_ms
    }

    assert {:ok, values} = Inputs.new(inputs)
    assert {:ok, _} = Admission.new(descriptor, values)
    {:ok, extra} = Registration.new(Map.put(F.registration_map(descriptor), "id", "extra"))

    for changed <- [
          %{inputs | now_ms: @last_ms + 1},
          %{inputs | now_ms: -1},
          put_in(inputs, [:registrations, "extra"], extra),
          put_in(inputs, [:registrations, "alternate.1"], extra)
        ] do
      assert {:error, %Error{code: :invalid_admission_inputs}} = Inputs.new(changed)
    end

    for key <- [:apis, :bindings] do
      field = Atom.to_string(key)
      {:ok, _} = Registration.new(Map.put(F.registration_map(descriptor), field, inputs[key]))

      for bad <- [
            [],
            duplicate_first(inputs[key]),
            [%{"id" => "extra", "version" => "1.0.0"} | inputs[key]]
          ] do
        assert {:error, %Error{}} = Inputs.new(Map.put(inputs, key, bad))

        assert {:error, %Error{}} =
                 Registration.new(Map.put(F.registration_map(descriptor), field, bad))
      end
    end
  end

  test "a full signer set and role map retain rollback and expiry checks at the ceiling" do
    descriptor = F.descriptor()
    versions = Map.new(1..32, &{"role.#{&1}", @last_ms})
    signers = Enum.map(1..32, &"key.#{&1}")

    update = %{
      "verifier_profile" => "consumer.update",
      "verifier_revision" => "update.1",
      "root_revision" => "root.1",
      "signature_receipt_sha256" => F.hash(),
      "metadata_versions" => versions,
      "high_water_versions" => versions,
      "threshold_required" => 32,
      "verified_signers" => signers,
      "expires_at_ms" => @last_ms,
      "revocation_revision" => "revocation.1",
      "rollback_checked" => true
    }

    decision =
      Map.merge(F.trust_map(descriptor), %{
        "mode" => "verified_update",
        "update" => update,
        "valid_until_ms" => @last_ms
      })

    {:ok, trust} = Trust.new(decision)
    inputs = %{F.inputs(descriptor) | trust: trust, now_ms: @last_ms - 1}
    assert {:ok, admitted} = Admission.new(descriptor, inputs)

    assert {:error, %Error{code: :trust_expired}} =
             Admission.revalidate(admitted, %{inputs | now_ms: @last_ms})

    extra = Map.put(versions, "extra", 1)

    for changed <- [
          %{"verified_signers" => tl(signers)},
          %{"verified_signers" => duplicate_first(signers)},
          %{"verified_signers" => ["extra" | signers]},
          %{"threshold_required" => 33},
          %{"metadata_versions" => extra, "high_water_versions" => extra},
          %{"metadata_versions" => Map.put(versions, "role.1", @last_ms - 1)},
          %{"high_water_versions" => Map.put(versions, "role.32", 0)}
        ] do
      assert {:error, %Error{}} = Trust.new(Map.put(decision, "update", Map.merge(update, changed)))
    end
  end

  defp restrict(current, descriptor, field, binding, grant) do
    {:ok, r} = Registration.new(put_in(F.registration_map(descriptor), ["limits", field], binding))
    {:ok, p} = Policy.new(put_in(F.policy_map(descriptor), ["limits", field], grant))
    %{current | registrations: %{descriptor.value["id"] => r}, policy: p}
  end

  defp refuse(template) do
    assert {:error, %Error{phase: :parse}} = Descriptor.decode(Jason.encode!(template))
  end

  defp duplicate_first([first, _ | rest]), do: [first, first | rest]

  defp tuples(tuple), do: [tuple | Enum.map(1..7, &Map.put(tuple, "id", "tuple.#{&1}"))]

  defp adapter do
    Map.merge(F.descriptor_map(), %{
      "kind" => "beam_adapter",
      "support" => Enum.map(1..64, &cell/1),
      "requires" => Enum.map(1..32, &"feature.#{&1}"),
      "permissions" => Enum.map(1..32, &permission/1),
      "extensions" => Map.new(1..16, &{"lab:key.#{&1}", &1})
    })
  end

  defp extra("support"), do: cell(65)
  defp extra("requires"), do: "feature.33"
  defp extra("permissions"), do: permission(33)

  defp cell(index) do
    %{
      "direction" => "consumed",
      "scheme" => "http",
      "operation" => "readproperty",
      "media_type" => "application/json",
      "security_scheme" => "consumer.#{index}"
    }
  end

  defp permission(index) do
    %{
      "kind" => "service",
      "resource" => "local.#{index}",
      "operations" => Enum.map(1..16, &"read.#{&1}")
    }
  end
end
