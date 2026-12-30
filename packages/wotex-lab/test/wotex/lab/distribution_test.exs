Code.require_file("../../../bin/support/distribution.exs", __DIR__)

defmodule Wotex.Lab.DistributionTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Lab.Check.Distribution

  @revision String.duplicate("a", 40)
  @source_digest "sha256:" <> String.duplicate("b", 64)

  @tag :tmp_dir
  test "the manifest binds sorted relative paths, sizes and bytes", %{tmp_dir: root} do
    put_file(root, "source/host.tar", "host")
    put_file(root, "hex/wotex-0.1.0.tar", "package")

    assert {:ok, manifest} = Distribution.build_manifest(root, @revision, @source_digest)
    assert manifest["schema_version"] == "wotex-lab-distribution/v1"

    assert Enum.map(manifest["artifacts"], & &1["path"]) ==
             ~w(hex/wotex-0.1.0.tar source/host.tar)

    assert :ok = Distribution.validate_manifest(manifest, root)
    assert {:ok, encoded} = Distribution.encode(manifest)
    assert {:ok, ^manifest} = Wotex.JSON.decode(encoded)

    put_file(root, "source/host.tar", "changed")
    assert {:error, :invalid_distribution} = Distribution.validate_manifest(manifest, root)
  end

  @tag :tmp_dir
  test "empty, forged, duplicated and escaping manifests fail closed", %{tmp_dir: root} do
    assert {:error, :invalid_distribution} =
             Distribution.build_manifest(root, @revision, @source_digest)

    put_file(root, "artifact", "ok")
    assert {:ok, manifest} = Distribution.build_manifest(root, @revision, @source_digest)
    [artifact] = manifest["artifacts"]

    for changed <- [
          Map.put(manifest, "unknown", true),
          Map.put(manifest, "revision", "main"),
          Map.put(manifest, "source_digest", "sha256:no"),
          Map.put(manifest, "artifacts", []),
          Map.put(manifest, "artifacts", [artifact, artifact]),
          Map.put(manifest, "artifacts", [%{artifact | "path" => "../artifact"}]),
          Map.put(manifest, "artifacts", [%{artifact | "bytes" => 0}]),
          Map.put(manifest, "artifacts", [%{artifact | "digest" => @source_digest}])
        ] do
      assert {:error, :invalid_distribution} = Distribution.validate_manifest(changed, root)
    end
  end

  test "candidate layouts are closed and release artifacts are atomic" do
    hex =
      ~w(wotex wotex_runtime wotex_binding_http wotex_binding_mqtt
         wotex_modbus wotex_coap wotex_bacnet wotex_opcua wotex_ble
         wotex_matter wotex_thread wotex_directory wotex_continuum
         wotex_profiles wotex_routines wotex_streams wotex_udp wotex_zigbee
         wotex_nx wotex_conformance wotex_lab)
      |> Enum.map(&"hex/#{&1}-0.1.0.tar")

    base =
      hex ++
        ~w(source/wotex-lab-workbench.tar source/wotex-lab-oci-context.tar
           source/wotex-lab-nerves.tar npm/wotex-lab-client-0.1.0.tgz)

    assert length(hex) == 21
    assert length(base) == 25

    assert Enum.map(Distribution.packages(), fn {app, _} -> "hex/#{app}-0.1.0.tar" end) ==
             hex

    assert Enum.all?(Distribution.packages(), fn {app, directory} ->
             Atom.to_string(app) == String.replace(directory, "-", "_")
           end)

    for package <- ~w(wotex_profiles wotex_routines wotex_streams wotex_udp wotex_zigbee) do
      incomplete = List.delete(base, "hex/#{package}-0.1.0.tar")

      assert {:error, :invalid_candidate_layout} =
               Distribution.validate_candidate_paths(incomplete, false)
    end

    assert :ok = Distribution.validate_candidate_paths(base, false)
    without_nerves = List.delete(base, "source/wotex-lab-nerves.tar")
    legacy = "source/wotex-lab-nerves-rpi4.tar"
    assert :ok = Distribution.validate_candidate_paths([legacy | without_nerves], false)
    assert {:error, :invalid_candidate_layout} = Distribution.validate_candidate_paths(base, true)

    release =
      base ++
        ~w(release/wotex-lab-workbench-aarch64-apple-darwin.tar.gz
           release/wotex-lab-workbench-source.tar
           static/wotex-lab-documentation.tar.gz)

    assert :ok = Distribution.validate_candidate_paths(release, false)
    assert :ok = Distribution.validate_candidate_paths(release, true)

    for changed <- [
          without_nerves,
          [legacy | base],
          ["source/wotex-lab-nerves.tar" | base],
          ["unknown" | base],
          [hd(base) | base],
          List.delete(base, hd(base)),
          ["release/wotex-lab-workbench-source.tar" | base],
          ["release/wotex-lab-workbench-aarch64-apple-darwin.tar.gz" | base],
          release -- ["static/wotex-lab-documentation.tar.gz"]
        ] do
      assert {:error, :invalid_candidate_layout} =
               Distribution.validate_candidate_paths(changed, false)
    end
  end

  defp put_file(root, relative, content) do
    path = Path.join(root, relative)
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, content)
  end
end
