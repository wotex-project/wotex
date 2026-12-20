defmodule Wotex.BLE.Check.Provisioned.UpdateVerifier do
  @moduledoc false

  alias Wotex.Runtime.Implementation.Trust

  @scope "isolated-bluez-check"
  @target "linux-aarch64"
  @max 9_007_199_254_740_991
  @signers ~w(first second)
  @prefix "wotex.bluez.update@1\0" <> @target <> "\0" <> @scope <> "\0"

  @spec current(map(), map()) :: tuple()
  def current(approval, authority) do
    with {:ok, receipt} <- verify(approval, authority),
         {:ok, committed} <- file("current", 40),
         true <- committed == receipt.record do
      trust(approval, receipt)
    else
      false -> {:error, :rollback_denied}
      error -> error
    end
  end

  @spec verify(map(), map()) :: tuple()
  def verify(approval, authority) do
    with :ok <- authority_state(authority),
         {:ok, root} <- file("root", 64),
         :ok <- root_check(root, authority.pin),
         {:ok, release} <- file(authority.name, byte_size(@prefix) + 272) do
      verify_release(release, root, approval, authority.clock.())
    end
  end

  defp authority_state(%{revoked: revoked, clock: clock})
       when is_function(clock, 0) and is_function(revoked, 0) do
    case revoked.() do
      [] -> :ok
      [name] when name in @signers -> {:error, :trust_revoked}
      _ -> {:error, :trust_unavailable}
    end
  end

  defp authority_state(_), do: {:error, :trust_unavailable}

  defp root_check(<<first::binary-size(32), second::binary-size(32)>> = root, pin) do
    if first != second and hex(hash(root)) == pin, do: :ok, else: {:error, :trust_unavailable}
  end

  defp file(name, size)
       when name in ~w(root current first next alternate expired foreign incomplete damaged) do
    path = Path.join("/authority", name)

    with {:ok, %{type: :regular, size: ^size, uid: 0, links: 1, mode: mode}} <- File.lstat(path),
         0o444 <- Bitwise.band(mode, 0o7777),
         {:ok, bytes} when byte_size(bytes) == size <- File.read(path) do
      {:ok, bytes}
    else
      _ -> {:error, :trust_unavailable}
    end
  end

  defp file(_, _), do: {:error, :trust_unavailable}

  defp verify_release(
         <<@prefix, version::64, expiry::64, anchor::binary-size(32), decision::binary-size(32),
           descriptor::binary-size(32), payload::binary-size(32), a::binary-size(64),
           b::binary-size(64)>> = release,
         <<first::binary-size(32), second::binary-size(32)>> = root,
         approval,
         now
       )
       when version in 1..@max and expiry in 1..@max and now in 0..@max do
    body = binary_part(release, 0, byte_size(release) - 128)

    cond do
      not (:crypto.verify(:eddsa, :none, body, a, [first, :ed25519]) and
               :crypto.verify(:eddsa, :none, body, b, [second, :ed25519])) ->
        {:error, :trust_unavailable}

      not matches?(approval, root, anchor, decision, descriptor, payload) ->
        {:error, :identity_mismatch}

      now >= expiry or expiry > approval.expiry ->
        {:error, :trust_expired}

      true ->
        digest = hash(release)

        {:ok,
         %{
           version: version,
           expiry: expiry,
           digest: hex(digest),
           record: <<version::64, digest::binary>>
         }}
    end
  end

  defp verify_release(_, _, _, _), do: {:error, :trust_unavailable}

  defp matches?(approval, root, anchor, decision, descriptor, payload) do
    assembly = approval.deployment.assembly

    anchor == hash(root) and hex(decision) == approval.approved and
      hex(descriptor) == approval.descriptor and hex(payload) == assembly["payload_identity"] and
      assembly["target"] == @target
  end

  defp trust(approval, receipt) do
    versions = %{"root" => 1, "targets" => receipt.version}

    Trust.new(%{
      "schema" => "wotex.implementation-trust@1",
      "mode" => "verified_update",
      "approval_id" => approval.approved,
      "scope" => @scope,
      "descriptor_sha256" => approval.descriptor,
      "deployment" => %{
        "kind" => "native_payload",
        "identity" => approval.deployment.assembly["payload_identity"]
      },
      "revision" => "targets.#{receipt.version}",
      "valid_until_ms" => receipt.expiry,
      "update" => %{
        "verifier_profile" => "isolated.bluez",
        "verifier_revision" => "1.0.0",
        "root_revision" => "root.1",
        "signature_receipt_sha256" => receipt.digest,
        "metadata_versions" => versions,
        "high_water_versions" => versions,
        "threshold_required" => 2,
        "verified_signers" => @signers,
        "expires_at_ms" => receipt.expiry,
        "revocation_revision" => "active.1",
        "rollback_checked" => true
      }
    })
  end

  defp hex(bytes), do: Base.encode16(bytes, case: :lower)
  defp hash(bytes), do: :crypto.hash(:sha256, bytes)
end
