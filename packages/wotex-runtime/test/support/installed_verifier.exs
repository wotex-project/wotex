defmodule InstalledVerifier do
  @moduledoc false

  alias Wotex.Runtime.Implementation.{Admission, Inputs, Trust}

  # Local cooperating writers share one root, one channel and a provisioned
  # version file. The consumer controls its directory and orphan recovery.
  @signers ["signer.a", "signer.b"]
  @root 7
  @max 9_007_199_254_740_991

  @spec check(:install | :current, map(), map(), term()) ::
          {:ok, Inputs.t()} | {:error, atom()}
  def check(mode, host, authority, {payload, signatures}) do
    with {:ok, version, expiry} <- target(host, payload),
         :ok <- authority_check(authority, expiry),
         :ok <- threshold(authority.keys, payload, signatures),
         digest = :crypto.hash(:sha256, encode({authority.keys, payload, signatures})),
         record = <<version::64, digest::binary>>,
         :ok <- high_water(mode, authority.path, record),
         {:ok, inputs} <- decision(host, authority, version, expiry, digest),
         {:ok, _} <- Admission.new(host.descriptor, inputs),
         :ok <- persist(mode, authority.path, record) do
      {:ok, inputs}
    else
      {:error, %{code: code}} -> {:error, code}
      error -> error
    end
  end

  def check(_, _, _, _), do: {:error, :trust_unavailable}

  defp target(
         host,
         %{
           profile: :consumer_v1,
           root: @root,
           targets: version,
           expires: expiry,
           identity: identity
         } = payload
       )
       when map_size(payload) == 5 and version in 1..@max and expiry in 1..@max do
    i = host.inputs

    expected = %{
      descriptor: host.descriptor.sha256,
      deployment: i.policy.value["deployment"],
      target: i.target,
      scope: i.scope
    }

    if identity === expected,
      do: {:ok, version, expiry},
      else: {:error, :identity_mismatch}
  end

  defp target(_, _), do: {:error, :trust_unavailable}

  defp authority_check(%{now: now, keys: keys, revoked: revoked}, expiry)
       when now in 0..@max and map_size(keys) == 2 and is_list(revoked) do
    cond do
      now >= expiry -> {:error, :trust_expired}
      Enum.any?(@signers, &(&1 in revoked)) -> {:error, :trust_revoked}
      true -> :ok
    end
  end

  defp authority_check(_, _), do: {:error, :trust_unavailable}

  defp threshold(keys, payload, signatures) when map_size(signatures) == 2 do
    bytes = encode(payload)

    valid =
      Enum.all?(@signers, fn name ->
        with <<key::binary-size(32)>> <- keys[name],
             <<signature::binary-size(64)>> <- signatures[name] do
          :crypto.verify(:eddsa, :none, bytes, signature, [key, :ed25519])
        else
          _ -> false
        end
      end)

    if valid and keys["signer.a"] != keys["signer.b"],
      do: :ok,
      else: {:error, :trust_unavailable}
  end

  defp threshold(_, _, _), do: {:error, :trust_unavailable}

  # Compare the versions before the range check. In OTP 29 before 29.0.6 the
  # x86-64 JIT overwrites the register that caches `last` when a bound of the
  # range check exceeds 32 bits (erlang/otp#11419). A comparison after that
  # check reads @max as the stored version and refuses every newer one.
  defp high_water(mode, path, <<version::64, _::binary>> = record) do
    case File.read(path) do
      {:ok, ^record} when mode == :current ->
        :ok

      {:ok, <<last::64, _::256>>} when mode == :install and version > last and last in 1..@max ->
        :ok

      {:ok, <<last::64, _::256>>} when last in 1..@max ->
        {:error, :rollback_denied}

      _ ->
        {:error, :trust_unavailable}
    end
  end

  defp decision(host, authority, version, expiry, digest) do
    i = host.inputs
    versions = %{"root" => @root, "targets" => version}

    update = %{
      "verifier_profile" => "consumer.updates",
      "verifier_revision" => "consumer.1",
      "root_revision" => "root.7",
      "signature_receipt_sha256" => Base.encode16(digest, case: :lower),
      "metadata_versions" => versions,
      "high_water_versions" => versions,
      "threshold_required" => 2,
      "verified_signers" => @signers,
      "expires_at_ms" => expiry,
      "revocation_revision" => authority.revision,
      "rollback_checked" => true
    }

    decision = %{
      "schema" => "wotex.implementation-trust@1",
      "approval_id" => "consumer.update",
      "descriptor_sha256" => host.descriptor.sha256,
      "deployment" => i.policy.value["deployment"],
      "scope" => i.scope,
      "mode" => "verified_update",
      "revision" => "targets.#{version}",
      "valid_until_ms" => expiry,
      "update" => update
    }

    with {:ok, trust} <- Trust.new(decision) do
      Inputs.new(%{Map.from_struct(i) | trust: trust, now_ms: authority.now})
    end
  end

  defp persist(:current, _, _), do: :ok

  defp persist(:install, path, record) do
    next = path <> ".next"

    case File.write(next, record, [:binary, :sync, :exclusive]) do
      :ok -> publish(path, next, record)
      {:error, _} -> {:error, :trust_unavailable}
    end
  end

  # A different admission can finish between checking the version and
  # claiming this name. Read again under the exclusive claim. Renaming
  # publishes the full record and releases the name in one operation.
  defp publish(path, next, record) do
    with :ok <- high_water(:install, path, record),
         :ok <- File.rename(next, path) do
      :ok
    else
      {:error, reason} ->
        File.rm(next)
        if reason == :rollback_denied, do: {:error, reason}, else: {:error, :trust_unavailable}
    end
  end

  defp encode(term), do: :erlang.term_to_binary(term, [:deterministic])
end
