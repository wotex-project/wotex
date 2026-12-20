for file <- ~w(isolation deployment processes),
    do: Code.require_file("../" <> file <> ".exs", __DIR__)

for file <- ~w(approval identity access witness owner),
    do: Code.require_file("../installed/" <> file <> ".exs", __DIR__)

Code.require_file("verifier.exs", __DIR__)

defmodule Wotex.BLE.Check.Provisioned.UpdateCheck do
  @moduledoc false

  alias Wotex.BLE.Check.Provisioned.{
    Access,
    Approval,
    Identity,
    Owner,
    Processes,
    UpdateVerifier,
    Witness
  }

  @spec run([String.t()]) :: :ok
  def run([phase, pin, root]) when phase in ["advance", "restart"] do
    observer = Identity.begin!(:updates)
    installed = Identity.installed!()
    initial = Witness.idle!()
    [] = initial.events
    42 = initial.value
    approval = %{Approval.load!(pin) | trust: :updates_only}
    true = approval.lock == installed.lock_sha256
    current = if phase == "advance", do: "first", else: "next"
    basis = authority(root, current)
    :ok = controls!(approval, basis, observer)
    ^initial = Witness.idle!()

    observed =
      case phase do
        "advance" -> advance!(approval, basis)
        "restart" -> restart!(approval, basis)
      end

    count = length(observed)
    :ok = Identity.openings!(observer, count)
    0 = map_size(Processes.running())
    final = Witness.idle!()
    ^final = Witness.sample(:finish)
    ^installed = Identity.installed!()
    :ok = Identity.finish!(observer)
    methods = Enum.frequencies_by(final.events, & &1["method"])
    ^count = methods["ReadValue"]
    ^count = methods["Gone"]
    [] = Map.keys(methods) -- ~w(ReadValue GetAll GetManagedObjects Gone)

    result = %{
      phase: phase,
      status: "passed",
      target: approval.deployment.assembly["target"],
      assembly: approval.deployment.pin,
      decision: approval.approved,
      descriptor: approval.descriptor,
      archives: approval.archives,
      installed: installed,
      root_sha256: root,
      policy: "isolated.1",
      instances: observed,
      starts: count,
      methods: methods
    }

    IO.write(["BLE_UPDATE=", JSON.encode!(result), "\n"])
    :ok
  end

  defp authority(pin, name) do
    %{
      pin: pin,
      name: name,
      clock: fn -> System.system_time(:millisecond) end,
      revoked: fn -> [] end
    }
  end

  defp decision(approval, basis) do
    verify = fn -> UpdateVerifier.current(approval, basis) end
    %{approval | trust: {:verified_update, verify}}
  end

  defp controls!(approval, basis, observer) do
    {:error, :trust_unavailable} = Access.new(approval, "absent", 1)
    other = if basis.name == "first", do: "next", else: "first"

    for {candidate, reason} <- [
          {%{basis | pin: nil}, :trust_unavailable},
          {%{basis | pin: String.duplicate("0", 64)}, :trust_unavailable},
          {%{basis | clock: fn -> nil end}, :trust_unavailable},
          {%{basis | clock: fn -> approval.expiry - 1000 end}, :trust_expired},
          {%{basis | name: "expired"}, :trust_expired},
          {%{basis | name: "damaged"}, :trust_unavailable},
          {%{basis | name: "incomplete"}, :trust_unavailable},
          {%{basis | name: "foreign"}, :identity_mismatch},
          {%{basis | name: "alternate"}, :rollback_denied},
          {%{basis | name: other}, :rollback_denied}
        ] do
      {:error, ^reason} = Access.new(decision(approval, candidate), "invalid", 1)
    end

    {revocable, revoke} = revocable(approval, basis)
    candidate = Access.new!(revocable, "held", 1)
    :ok = revoke.()
    {:error, :trust_revoked, %{state: %{state: :rejected}}} = Owner.open(candidate)
    {:error, :trust_revoked} = Access.new(revocable, "denied", 1)
    0 = map_size(Processes.running())
    Identity.openings!(observer, 0)
  end

  defp revocable(approval, basis) do
    revocation = :atomics.new(1, [])
    revoked = fn -> if :atomics.get(revocation, 1) == 1, do: ["second"], else: [] end
    revoke = fn -> :atomics.compare_exchange(revocation, 1, 0, 1) end
    {decision(approval, %{basis | revoked: revoked}), revoke}
  end

  defp advance!(approval, first) do
    allowed = decision(approval, first)
    held = Access.new!(allowed, "pending", 1)
    {:ok, opened} = Owner.open(Access.new!(allowed, "updated", 1))
    original = Owner.discover!(opened)
    {:ok, <<42>>} = Owner.read(original)
    before = Witness.sample()
    next = %{first | name: "next"}
    IO.write("READY_FOR_VERIFIED_UPDATE\n")
    await!(approval, next, Witness.now() + 45_000)

    {:error, :rollback_denied} = Owner.read(original)
    {:error, :rollback_denied, %{state: %{state: :rejected}}} = Owner.open(held)
    {:error, :rollback_denied} = Access.new(allowed, "updated", 2)
    replacement = Access.new!(decision(approval, next), "updated", 2)
    {:error, %{code: :cleanup_unconfirmed}} = Owner.replace(original, replacement)
    ^before = Witness.sample()
    stopped = Owner.close!(original)
    Witness.idle!()
    0 = map_size(Processes.running())

    {:ok, ready} = Owner.replace(stopped, replacement)
    fresh = Owner.discover!(ready)
    false = fresh.sender == original.sender
    {:error, :unavailable} = Owner.read(original)
    {:ok, <<42>>} = Owner.read(fresh)
    [observation!(stopped, 1), observation!(Owner.close!(fresh), 2)]
  end

  defp await!(approval, next, deadline) do
    case UpdateVerifier.current(approval, next) do
      {:ok, _} ->
        :ok

      {:error, :rollback_denied} ->
        true = Witness.now() < deadline
        Process.sleep(25)
        await!(approval, next, deadline)
    end
  end

  defp restart!(approval, basis) do
    {allowed, revoke} = revocable(approval, basis)
    {:ok, opened} = Owner.open(Access.new!(allowed, "restart", 1))
    route = Owner.discover!(opened)
    {:ok, <<42>>} = Owner.read(route)
    before = Witness.sample()
    :ok = revoke.()
    {:error, :trust_revoked} = Owner.read(route)
    {:error, :trust_revoked} = Owner.write(route, 99, :request)
    {:error, :trust_revoked} = Access.new(allowed, "restart", 2)
    ^before = Witness.sample()
    [observation!(Owner.close!(route, :revoke), 2)]
  end

  defp observation!(stopped, version) do
    :stopped = stopped.state.state
    :confirmed_local = stopped.state.cleanup_outcome
    true = Processes.retired?(stopped.proof)
    trust = stopped.inputs.trust.value
    "verified_update" = trust["mode"]
    receipt = trust["update"]
    2 = receipt["threshold_required"]
    ["first", "second"] = receipt["verified_signers"]
    %{"root" => 1, "targets" => ^version} = receipt["metadata_versions"]
    true = receipt["metadata_versions"] == receipt["high_water_versions"]

    %{
      trust: trust["revision"],
      threshold: receipt["threshold_required"],
      receipt: receipt["signature_receipt_sha256"],
      generation: stopped.key.generation,
      plan: stopped.identity,
      cleanup: "confirmed_local"
    }
  end
end

Wotex.BLE.Check.Provisioned.UpdateCheck.run(System.argv())
