defmodule Wotex.OPCUA.Native.SourceTest do
  @moduledoc false

  use ExUnit.Case, async: true
  alias Wotex.OPCUA.Native.Source
  doctest Source

  @manifest Path.expand("../../../../priv/fixtures/native-sources-v1.json", __DIR__)

  test "WOP-X01 WOP-X02 source selectors bind exact reviewed runtime archive identities" do
    bytes = File.read!(@manifest)
    manifest = Jason.decode!(bytes)
    assert Source.manifest_digest() == Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)

    assert manifest["version"] == "1.5.0"
    assert {:ok, %{version: "3.5.10", sha256: openssl}} = Source.fetch(:openssl)
    assert openssl == "d02b6e969838d102887af8f3956e2710472dae2a070b4d943f5c76d1885a5672"

    for {name, root} <- [
          open62541: "open62541-ad6f0f2272e25ef3e13ea526645fa7971606c901",
          openssl: "openssl-938b2b47eb2a7c2d12fd0f23aa14b560249883ca"
        ] do
      {:ok, source} = Source.fetch(name)
      recorded = Enum.find(manifest["sources"], &(&1["name"] == Atom.to_string(name)))
      assert source.root == root

      assert Map.drop(source, [:root]) ==
               Map.new(recorded, fn {k, v} -> {String.to_existing_atom(k), v} end)

      assert Regex.match?(~r/\A[0-9a-f]{64}\z/, source.sha256)
      assert Regex.match?(~r/\A[0-9a-f]{40}\z/, source.commit)
    end

    for value <- [nil, "openssl", :system, :peer, %{}, []] do
      assert Source.fetch(value) == {:error, :unsupported_native_source}
    end
  end

  test "WOP-X01 reviewed SDK patch script binds every original and modified file digest" do
    [patch] = Jason.decode!(File.read!(@manifest))["sdk_patches"]
    script = File.read!(Application.app_dir(:wotex_opcua, "priv/native/" <> patch["path"]))
    assert patch["sha256"] == Base.encode16(:crypto.hash(:sha256, script), case: :lower)
    assert patch["modified_source_license"] == "MPL-2.0"

    for file <- patch["files"] do
      assert script =~ file["path"]
      assert script =~ file["before_sha256"]
      assert script =~ file["after_sha256"]
    end
  end
end
