Code.require_file("verifier.exs", __DIR__)

defmodule Wotex.BLE.Check.Provisioned.UpdateControl do
  @moduledoc false

  alias Wotex.BLE.Check.Provisioned.UpdateVerifier

  @current "/authority/current"
  @claim "/authority/current.next"

  @spec run([String.t()]) :: :ok
  def run(["issue", pin]) do
    [] = File.ls!("/authority")
    approval = approved!(pin)
    root = issue!(approval)
    authority = authority(root, "first")
    {:ok, receipt} = UpdateVerifier.verify(approval, authority)
    :ok = put(@current, receipt.record)
    {:ok, _} = UpdateVerifier.current(approval, authority)
    {:error, :rollback_denied} = advance(approval, authority)
    :ok = reject_invalid(approval, root)
    IO.write("ROOT_SHA256=#{root}\n")
  end

  def run(["advance", pin, root]) do
    approval = approved!(pin)
    previous = authority(root, "first")
    {:ok, _} = UpdateVerifier.current(approval, previous)
    next = authority(root, "next")
    {:error, :rollback_denied} = UpdateVerifier.current(approval, next)
    before = File.read!(@current)
    :ok = put(@claim, "incomplete")
    {:error, :claim_unavailable} = advance(approval, next)
    "incomplete" = File.read!(@claim)
    ^before = File.read!(@current)
    {:ok, _} = UpdateVerifier.current(approval, previous)
    File.rm!(@claim)

    :ok = advance(approval, next)
    {:ok, _} = UpdateVerifier.current(approval, next)
    after_commit = File.read!(@current)
    false = before == after_commit

    for name <- ~w(first next alternate) do
      {:error, :rollback_denied} = advance(approval, authority(root, name))
      ^after_commit = File.read!(@current)
    end

    IO.write("verified commit 2, refused interruption, replay and rollback\n")
  end

  defp approved!(pin) do
    raw = File.read!("/decision/approval.json")
    ^pin = hex(hash(raw))
    record = JSON.decode!(raw)
    "blocked" = record["release"]
    [] = record["exceptions"]
    "isolated-bluez-check" = record["scope"]
    "isolated-software-check-only" = record["disposition"]
    assembly = File.read!("/opt/ble/assembly.json")
    true = hex(hash(assembly)) == record["assembly_sha256"]

    %{
      approved: pin,
      expiry: record["valid_until_ms"],
      descriptor: record["descriptor_sha256"],
      deployment: %{assembly: JSON.decode!(assembly)}
    }
  end

  # Secret keys never leave this provisioning process. Only these public
  # fixtures and the externally retained digest survive its exit.
  defp issue!(approval) do
    {first, a} = :crypto.generate_key(:eddsa, :ed25519)
    {second, b} = :crypto.generate_key(:eddsa, :ed25519)
    root = first <> second
    :ok = put("/authority/root", root)
    expiry = approval.expiry - 1000

    for {name, version, until, descriptor} <- [
          {"first", 1, expiry, approval.descriptor},
          {"next", 2, expiry, approval.descriptor},
          {"alternate", 2, expiry - 1, approval.descriptor},
          {"expired", 3, System.system_time(:millisecond), approval.descriptor},
          {"foreign", 3, expiry, String.duplicate("0", 64)}
        ] do
      body =
        IO.iodata_to_binary([
          "wotex.bluez.update@1",
          0,
          "linux-aarch64",
          0,
          "isolated-bluez-check",
          0,
          <<version::64, until::64>>,
          hash(root),
          decode!(approval.approved),
          decode!(descriptor),
          decode!(approval.deployment.assembly["payload_identity"])
        ])

      left = :crypto.sign(:eddsa, :none, body, [a, :ed25519])
      right = :crypto.sign(:eddsa, :none, body, [b, :ed25519])
      :ok = put("/authority/" <> name, [body, left, right])

      if name == "next" do
        :ok = put("/authority/incomplete", [body, left])
        :ok = put("/authority/damaged", [body, left, left])
      end
    end

    hex(hash(root))
  end

  defp authority(pin, name) do
    %{
      pin: pin,
      name: name,
      revoked: fn -> [] end,
      clock: fn -> System.system_time(:millisecond) end
    }
  end

  defp reject_invalid(approval, root) do
    prior = File.read!(@current)

    for {name, code} <- [
          {"expired", :trust_expired},
          {"foreign", :identity_mismatch},
          {"damaged", :trust_unavailable},
          {"incomplete", :trust_unavailable}
        ] do
      {:error, ^code} = advance(approval, authority(root, name))
      ^prior = File.read!(@current)
    end

    :ok
  end

  defp advance(approval, authority) do
    with {:ok, receipt} <- UpdateVerifier.verify(approval, authority),
         :ok <- newer(receipt.version) do
      case put(@claim, receipt.record) do
        :ok -> publish(approval, authority, receipt)
        {:error, _} -> {:error, :claim_unavailable}
      end
    end
  end

  defp publish(approval, authority, receipt) do
    with {:ok, ^receipt} <- UpdateVerifier.verify(approval, authority),
         :ok <- newer(receipt.version),
         :ok <- File.rename(@claim, @current) do
      :ok
    else
      error ->
        File.rm!(@claim)
        error
    end
  end

  defp newer(version) do
    case File.read(@current) do
      {:ok, <<old::64, _::256>>} when old > 0 and version > old -> :ok
      {:ok, <<_::320>>} -> {:error, :rollback_denied}
      _ -> {:error, :trust_unavailable}
    end
  end

  defp put(path, data) do
    with :ok <- File.write(path, data, [:exclusive, :sync, :binary]), do: File.chmod!(path, 0o444)
  end

  defp hash(data), do: :crypto.hash(:sha256, data)
  defp hex(bytes), do: Base.encode16(bytes, case: :lower)
  defp decode!(hex), do: Base.decode16!(hex, case: :lower)
end

Wotex.BLE.Check.Provisioned.UpdateControl.run(System.argv())
