Code.require_file("../../../bin/support/client_archive.exs", __DIR__)

defmodule Wotex.Lab.ClientArchiveTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Lab.Check.ClientArchive

  @files ~w(LICENSE README.md dist/index.d.ts dist/index.js package.json)
  @generated Map.new(@files, fn name -> {name, "expected #{name} bytes"} end)
  @moduletag :tmp_dir

  test "an npm archive must contain each generated file exactly once", %{tmp_dir: root} do
    entries = Enum.map(@files, &{&1, Map.fetch!(@generated, &1)})
    [license | rest] = entries

    assert :ok = ClientArchive.validate(archive(root, Enum.reverse(entries)), @generated)

    for changed <- [
          rest,
          [license | entries],
          [{"test/client.test.mjs", "test"} | entries],
          [{"other", "hello"} | rest],
          [{"LICENSE", "expected LICENSe bytes"} | rest],
          List.keyreplace(entries, "dist/index.js", 0, {"dist/index.js", "changed"}),
          List.keyreplace(entries, "dist/index.d.ts", 0, {"dist/index.d.ts", "changed"})
        ] do
      assert {:error, :invalid_client_archive} =
               ClientArchive.validate(archive(root, changed), @generated)
    end
  end

  test "truncated and over-budget client archives cannot be accepted", %{tmp_dir: root} do
    valid = archive(root, Map.to_list(@generated))
    large = :binary.copy("x", 131_073)

    for data <- [
          <<>>,
          "invalid",
          binary_part(valid, 0, byte_size(valid) - 1),
          large
        ] do
      assert {:error, :invalid_client_archive} = ClientArchive.validate(data, @generated)
    end

    oversized = Map.put(@generated, "LICENSE", large)
    bytes = archive(root, Map.to_list(oversized))
    assert byte_size(bytes) < 131_072
    assert {:error, :invalid_client_archive} = ClientArchive.validate(bytes, oversized)
  end

  test "the installed package has no additional dependencies, links or byte changes", %{
    tmp_dir: root
  } do
    modules = Path.join(root, "node_modules")
    package = Path.join(modules, "@wotex/lab-client")
    File.mkdir_p!(Path.join(package, "dist"))

    for {name, data} <- @generated, do: File.write!(Path.join(package, name), data)
    assert :ok = ClientArchive.installed(root, @generated)
    File.write!(Path.join(modules, ".package-lock.json"), "{}")
    assert :ok = ClientArchive.installed(root, @generated)

    lock = Path.join(modules, ".package-lock.json")
    File.rm!(lock)
    File.ln_s!(Path.join(package, "package.json"), lock)
    assert {:error, :invalid_installed_client} = ClientArchive.installed(root, @generated)
    File.rm!(lock)

    for name <- ~w(extra @wotex/extra @wotex/lab-client/extra @wotex/lab-client/dist/extra) do
      path = Path.join(modules, name)
      File.mkdir!(path)
      assert {:error, :invalid_installed_client} = ClientArchive.installed(root, @generated)
      File.rmdir!(path)
    end

    file = Path.join(package, "dist/index.js")
    File.write!(file, "edited source")
    assert {:error, :invalid_installed_client} = ClientArchive.installed(root, @generated)
    File.rm!(file)
    assert {:error, :invalid_installed_client} = ClientArchive.installed(root, @generated)
    alias_path = Path.join(root, "same-bytes")
    File.write!(alias_path, Map.fetch!(@generated, "dist/index.js"))
    File.ln_s!(alias_path, file)
    assert {:error, :invalid_installed_client} = ClientArchive.installed(root, @generated)
  end

  defp archive(root, entries) do
    path = Path.join(root, "client.tgz")
    members = for {name, bytes} <- entries, do: {~c"package/#{name}", bytes}
    :ok = :erl_tar.create(String.to_charlist(path), members, [:compressed])
    File.read!(path)
  end
end
