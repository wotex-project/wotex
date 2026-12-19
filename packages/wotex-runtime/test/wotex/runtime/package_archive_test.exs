Code.require_file("../../../bin/package_archive.exs", __DIR__)

defmodule Wotex.Runtime.PackageArchiveTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Runtime.Check.PackageArchive

  @root ~w(.formatter.exs mix.exs README.md usage-rules.md LICENSE NOTICE CHANGELOG.md)

  setup do
    suffix = Base.url_encode64(:crypto.strong_rand_bytes(16), padding: false)
    directory = Path.join(System.tmp_dir!(), "runtime-input-" <> suffix)
    File.mkdir!(directory)
    on_exit(fn -> File.rm_rf!(directory) end)
    %{tmp_dir: directory}
  end

  test "pinned inputs require both files, exact digests and no implicit source", %{tmp_dir: tmp} do
    runtime = Path.join(tmp, "runtime.tar")
    core = Path.join(tmp, "core.tar")
    File.write!(runtime, "runtime bytes")
    File.write!(core, "core bytes")
    a = PackageArchive.sha256("runtime bytes")
    b = PackageArchive.sha256("core bytes")
    pair = ["--archive", runtime, "--sha256", a, "--core-archive", core, "--core-sha256", b]

    assert :build = PackageArchive.inputs([], nil)
    assert :build = PackageArchive.inputs([], core)
    assert {:ok, "runtime bytes", "core bytes"} = PackageArchive.inputs(pair, nil)
    assert {:error, _} = PackageArchive.inputs(pair, core)

    for changed <- [
          Enum.take(pair, 4),
          Enum.drop(pair, 4),
          List.replace_at(pair, 1, "runtime.tar"),
          List.replace_at(pair, 5, "core.tar"),
          List.replace_at(pair, 3, b),
          List.replace_at(pair, 7, a),
          List.replace_at(pair, 3, String.upcase(a)),
          ["--unknown" | pair],
          pair ++ ["--sha256", a]
        ] do
      assert {:error, _} = PackageArchive.inputs(changed, nil)
    end

    File.write!(core, "different")
    assert {:error, _} = PackageArchive.inputs(pair, nil)
    File.rm!(runtime)
    assert {:error, _} = PackageArchive.inputs(pair, nil)
  end

  test "a pinned pair still needs the exact Hex envelope, inventory and Runtime source", %{
    tmp_dir: tmp
  } do
    files =
      for path <- @root ++ Path.wildcard("lib/**/*.ex") do
        {String.to_charlist(path), File.read!(path)}
      end

    bytes = archive(files, tmp)
    assert {:ok, members} = PackageArchive.verify(bytes, :runtime)
    assert Enum.sort(members) == Enum.sort(files)
    assert {:error, _} = PackageArchive.verify(bytes, :core)
    assert {:error, _} = PackageArchive.verify(archive(files, tmp, "wrong"), :runtime)
    assert {:error, _} = PackageArchive.verify("incomplete", :runtime)

    for altered <- [
          tl(files),
          [hd(files) | files],
          [{~c"docs/guide.md", "notes"} | files],
          List.keyreplace(files, ~c"README.md", 0, {~c"README.md", "other"})
        ] do
      assert {:error, _} = PackageArchive.verify(archive(altered, tmp), :runtime)
    end
  end

  defp archive(files, tmp, checksum \\ nil) do
    metadata = "test-only metadata"
    contents = pack(files, tmp, [:compressed])
    computed = Base.encode16(:crypto.hash(:sha256, ["3", metadata, contents]))

    pack(
      [
        {~c"VERSION", "3"},
        {~c"CHECKSUM", checksum || computed},
        {~c"metadata.config", metadata},
        {~c"contents.tar.gz", contents}
      ],
      tmp,
      []
    )
  end

  defp pack(entries, tmp, options) do
    path = Path.join(tmp, "members.tar")
    :ok = :erl_tar.create(String.to_charlist(path), entries, options)
    File.read!(path)
  end
end
