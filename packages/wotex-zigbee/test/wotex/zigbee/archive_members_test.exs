Code.require_file("../../../bin/archive_members.exs", __DIR__)

defmodule Wotex.Zigbee.ArchiveMembersTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Zigbee.Check.ArchiveMembers

  setup_all do
    names = ~w(.formatter.exs mix.exs README.md usage-rules.md CHANGELOG.md LICENSE NOTICE lib)
    paths = names ++ Path.wildcard("lib/**")
    files = for path <- paths, File.regular?(path), do: {to_charlist(path), File.read!(path)}

    metadata = %{
      "app" => "wotex_zigbee",
      "name" => "wotex_zigbee",
      "version" => Mix.Project.config()[:version],
      "elixir" => "~> 1.18",
      "licenses" => ["Apache-2.0"],
      "build_tools" => ["mix"],
      "files" => paths,
      "requirements" => %{
        "circuits_uart" => %{
          "app" => "circuits_uart",
          "optional" => false,
          "repository" => "hexpm",
          "requirement" => "~> 1.6"
        }
      }
    }

    %{files: files, metadata: metadata, archive: pack(metadata, files)}
  end

  @tag :tmp_dir
  test "member order may differ if both bytes and metadata agree", c do
    names = Enum.map(c.files, &elem(&1, 0))
    forward = repack(c, c.files)
    reversed = repack(c, Enum.reverse(c.files))
    assert member_names(forward) == names
    assert member_names(reversed) == Enum.reverse(names)
    expected = Map.new(c.files, fn {name, bytes} -> {List.to_string(name), bytes} end)
    assert ArchiveMembers.verify!(c.archive) == expected
    assert ArchiveMembers.verify!(forward) == expected
    assert ArchiveMembers.verify!(reversed) == expected
  end

  test "a pinned file still requires an intact Hex checksum", c do
    {:ok, %{inner_checksum: digest}} = :mix_hex_tarball.unpack(c.archive, :memory)
    corrupt = :binary.replace(c.archive, Base.encode16(digest), String.duplicate("0", 64))
    refute corrupt == c.archive

    assert_raise RuntimeError, ~r/unexpected Zigbee archive/, fn ->
      ArchiveMembers.verify!(corrupt)
    end
  end

  @tag :tmp_dir
  test "a new package checksum cannot excuse missing, extra, repeated or changed files", c do
    for changed <- [
          List.keydelete(c.files, ~c"usage-rules.md", 0),
          [{~c"AGENTS.md", "local"} | c.files],
          [hd(c.files) | c.files],
          List.keyreplace(c.files, ~c"README.md", 0, {~c"README.md", "different"})
        ] do
      archive = repack(c, changed)
      assert member_names(archive) == Enum.map(changed, &elem(&1, 0))

      assert_raise RuntimeError, ~r/unexpected Zigbee archive/, fn ->
        ArchiveMembers.verify!(archive)
      end
    end
  end

  test "identical source cannot replace the package or its runtime dependency", c do
    for metadata <- [
          Map.put(c.metadata, "version", "99.0.0"),
          Map.put(c.metadata, "name", "another"),
          Map.update!(c.metadata, "files", &tl/1),
          Map.put(c.metadata, "requirements", %{}),
          put_in(c.metadata, ["requirements", "circuits_uart", "optional"], true),
          put_in(c.metadata, ["requirements", "circuits_uart", "requirement"], ">= 0.1.0")
        ] do
      archive = pack(metadata, c.files)

      assert_raise RuntimeError, ~r/unexpected Zigbee archive/, fn ->
        ArchiveMembers.verify!(archive)
      end
    end
  end

  @tag :tmp_dir
  test "pin selection admits only the named regular archive at its original digest", c do
    path = Path.expand("selected.tar", c.tmp_dir)
    File.write!(path, c.archive)
    digest = ArchiveMembers.digest(c.archive)
    assert ArchiveMembers.pinned!(path, digest) == c.archive

    for other <- [Path.relative_to_cwd(path), path <> ".absent", c.tmp_dir] do
      assert_raise RuntimeError, ~r/absolute archive path/, fn ->
        ArchiveMembers.pinned!(other, digest)
      end
    end

    File.write!(path, c.archive <> <<0>>)

    assert_raise RuntimeError, ~r/absolute archive path/, fn ->
      ArchiveMembers.pinned!(path, digest)
    end
  end

  defp pack(metadata, files) do
    {:ok, %{tarball: archive}} = :mix_hex_tarball.create(metadata, files)
    archive
  end

  # Hex releases may sort members or refuse duplicates during creation.
  # Exercise the receiver with the requested layout and a valid checksum.
  defp repack(context, files) do
    {:ok, outer} = :erl_tar.extract({:binary, context.archive}, [:memory])
    {_, metadata} = List.keyfind(outer, ~c"metadata.config", 0)
    inner = Path.join(context.tmp_dir, "inner.tar.gz")
    :ok = :erl_tar.create(String.to_charlist(inner), files, [:compressed])
    bytes = File.read!(inner)
    checksum = Base.encode16(:crypto.hash(:sha256, ["3", metadata, bytes]))

    entries =
      outer
      |> List.keyreplace(~c"contents.tar.gz", 0, {~c"contents.tar.gz", bytes})
      |> List.keyreplace(~c"CHECKSUM", 0, {~c"CHECKSUM", checksum})

    path = Path.join(context.tmp_dir, "archive.tar")
    :ok = :erl_tar.create(String.to_charlist(path), entries, [])
    File.read!(path)
  end

  defp member_names(bytes) do
    {:ok, outer} = :erl_tar.extract({:binary, bytes}, [:memory])
    {_, inner} = List.keyfind(outer, ~c"contents.tar.gz", 0)
    {:ok, names} = :erl_tar.table({:binary, inner}, [:compressed])
    names
  end
end
