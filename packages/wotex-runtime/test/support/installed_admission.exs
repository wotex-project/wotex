defmodule InstalledAdmissionTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Runtime.Implementation.{Admission, Error, Inputs, Policy, Registration, Trust}

  setup_all do
    assert :crypto in Application.spec(:wotex_runtime, :applications)
    deployment = InstalledRuntime.deployment()
    {:ok, host: InstalledRuntime.install(deployment), deployment: deployment}
  end

  test "zero, one and two installed registrations never select a neighbour", %{
    host: host,
    deployment: deployment
  } do
    other = InstalledRuntime.install(deployment, "consumer.other")
    inputs = host.inputs
    both = Map.merge(inputs.registrations, other.inputs.registrations)

    assert {:error, %Error{code: :registration_missing}} =
             Admission.new(host.descriptor, %{inputs | registrations: %{}})

    assert {:error, %Error{code: :registration_missing}} =
             Admission.new(host.descriptor, other.inputs)

    assert {:ok, exact} = Admission.new(host.descriptor, inputs)
    assert {:ok, ^exact} = Admission.new(host.descriptor, %{inputs | registrations: both})

    assert {:error, %Error{code: :identity_mismatch}} =
             Admission.new(host.descriptor, %{other.inputs | registrations: both})

    assert exact.value["deployment"] == deployment
  end

  test "only an unchanged current decision starts a supervised decoder", %{host: host} do
    plan = InstalledRuntime.plan(host, 1)
    supervisor = start_supervised!({Task.Supervisor, max_children: 1})
    trace = :trace.session_create(__MODULE__, self(), [])

    try do
      1 = :trace.process(trace, supervisor, true, [:procs])

      for {code, inputs} <- refusals(host) do
        assert {:error, %Error{code: ^code}} =
                 InstalledRuntime.decode(host, plan, supervisor, "denied", "1.2300", fn ->
                   inputs
                 end)
      end

      barrier(trace, supervisor)
      refute_received {:trace, ^supervisor, :spawn, _, _}

      assert {:ok, result} =
               InstalledRuntime.decode(host, plan, supervisor, "allowed", "1.2300", fn ->
                 host.inputs
               end)

      assert result.value == %{"type" => "decimal", "coefficient" => "123", "exponent" => -2}
      assert result.deployment == host.inputs.policy.value["deployment"]
      assert result.contract_sha256 == host.contract["sha256"]
      assert result.instance_key == plan.instance_key
      assert result.request_id == "allowed"

      barrier(trace, supervisor)
      assert_received {:trace, ^supervisor, :spawn, worker, _}
      refute_received {:trace, ^supervisor, :spawn, _, _}
      refute Process.alive?(worker)
      assert Task.Supervisor.children(supervisor) == []
    after
      :trace.session_destroy(trace)
    end
  end

  test "an updated trust decision has its own horizon and cannot silently become a pin", %{
    host: host
  } do
    pinned = host.inputs

    update = %{
      "verifier_profile" => "consumer.updates",
      "verifier_revision" => "consumer.1",
      "root_revision" => "root.7",
      "signature_receipt_sha256" => String.duplicate("b", 64),
      "metadata_versions" => %{"root" => 7, "targets" => 12},
      "high_water_versions" => %{"root" => 7, "targets" => 11},
      "threshold_required" => 2,
      "verified_signers" => ["signer.a", "signer.b"],
      "expires_at_ms" => 200,
      "revocation_revision" => "review.1",
      "rollback_checked" => true
    }

    decision =
      Map.merge(pinned.trust.value, %{
        "mode" => "verified_update",
        "valid_until_ms" => 180,
        "update" => update
      })

    {:ok, verified} = Trust.new(decision)
    {:ok, inputs} = Inputs.new(%{Map.from_struct(pinned) | trust: verified})
    {:ok, admission} = Admission.new(host.descriptor, inputs)
    assert :ok = Admission.revalidate(admission, %{inputs | now_ms: 179})

    assert {:error, %Error{code: :trust_expired}} =
             Admission.revalidate(admission, %{inputs | now_ms: 180})

    assert {:error, %Error{code: :stale_admission}} = Admission.revalidate(admission, pinned)

    for changed <- [
          Map.put(update, "root_revision", nil),
          Map.put(update, "rollback_checked", false),
          Map.put(update, "verified_signers", ["signer.a", "signer.a"]),
          Map.put(update, "verified_signers", ["signer.a"]),
          Map.put(update, "metadata_versions", %{"root" => 7}),
          put_in(update, ["metadata_versions", "targets"], 10)
        ] do
      assert {:error, %Error{}} = Trust.new(Map.put(decision, "update", changed))
    end

    assert {:error, %Error{code: :invalid_admission_inputs}} =
             Admission.revalidate(admission, %{inputs | now_ms: nil})

    {:ok, renewed} = Trust.new(put_in(decision, ["update", "revocation_revision"], "review.2"))

    assert {:error, %Error{code: :stale_admission}} =
             Admission.revalidate(admission, %{inputs | trust: renewed})
  end

  defp refusals(%{inputs: i, descriptor: d}) do
    {:ok, denied} = Policy.new(Map.put(i.policy.value, "security_status", "denied"))
    {:ok, changed} = Policy.new(Map.put(i.policy.value, "revision", "policy.2"))
    {:ok, trust} = Trust.new(Map.put(i.trust.value, "revision", "trust.2"))
    {:ok, expired} = Trust.new(Map.put(i.trust.value, "valid_until_ms", i.now_ms))
    registered = i.registrations[d.value["id"]]

    {:ok, other} =
      Registration.new(
        put_in(registered.value, ["deployment", "identity"], String.duplicate("0", 64))
      )

    [
      registration_missing: %{i | registrations: %{}},
      identity_mismatch: %{i | registrations: %{d.value["id"] => other}},
      identity_mismatch: %{i | scope: "other.consumer"},
      stale_admission: %{i | now_ms: i.now_ms - 1},
      stale_admission: %{i | trust: trust},
      stale_admission: %{i | policy: changed},
      trust_expired: %{i | trust: expired},
      security_denied: %{i | policy: denied}
    ]
  end

  defp barrier(trace, supervisor) do
    ack = :trace.delivered(trace, supervisor)
    assert_receive {:trace_delivered, ^supervisor, ^ack}, 1_000
  end
end
