Code.require_file("../../../bin/archive_inputs.exs", __DIR__)

defmodule Wotex.Modbus.ArchiveInputsTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Modbus.Check.ArchiveInputs

  @moduletag :tmp_dir

  setup %{tmp_dir: root} do
    source = Path.join(root, "source")
    File.mkdir_p!(Path.join(source, "lib"))
    File.mkdir_p!(Path.join(source, "priv/fixtures"))

    entries =
      for name <- ~w(.formatter.exs mix.exs README.md usage-rules.md LICENSE NOTICE CHANGELOG.md
                     lib/value.ex priv/fixtures/sample.json) do
        bytes = "sample " <> name
        File.write!(Path.join(source, name), bytes)
        {String.to_charlist(name), bytes}
      end

    %{source: source, entries: entries}
  end

  test "a pinned installation requires an explicit directory and all three pins", ctx do
    dir = ctx.tmp_dir
    a = digest("core")
    b = digest("runtime")
    c = digest("modbus")
    args = ["--candidates", dir, a, b, c]
    pinned = {dir, %{wotex: a, wotex_runtime: b, wotex_modbus: c}}
    link = Path.join(dir, "linked")
    File.ln_s!(ctx.source, link)

    assert {false, :build} = ArchiveInputs.selection!([])
    assert {true, :build} = ArchiveInputs.selection!(["--emit-exchange"])
    assert {false, ^pinned} = ArchiveInputs.selection!(args)
    assert {true, ^pinned} = ArchiveInputs.selection!(["--emit-exchange" | args])

    for bad <- [
          ["--unknown"],
          ["--emit-exchange", "--emit-exchange"],
          ["--candidates", dir, a, b, c, "extra"],
          Enum.drop(args, -1),
          List.replace_at(args, 1, "."),
          List.replace_at(args, 1, link),
          List.replace_at(args, 1, link <> "/"),
          List.replace_at(args, 1, Path.join(dir, "absent")),
          List.replace_at(args, 2, String.upcase(a)),
          List.replace_at(args, 3, b <> "\n"),
          List.replace_at(args, 4, "short")
        ] do
      assert_raise ArgumentError, fn -> ArchiveInputs.selection!(bad) end
    end
  end

  test "the registry serves only the exact pinned copy even after source replacement", ctx do
    source = build(ctx.tmp_dir, ctx.entries)
    bytes = File.read!(source)
    dest = registry_copy(ctx)
    assert :ok = ArchiveInputs.copy_pinned!(ctx.tmp_dir, dest, digest(bytes))
    File.write!(source, "changed")
    assert File.read!(dest) == bytes
    manifest = ArchiveInputs.inspect!(:wotex_modbus, dest, ctx.source)
    assert manifest["sha256"] == digest(bytes)

    assert_raise File.Error, fn ->
      ArchiveInputs.copy_pinned!(ctx.tmp_dir, dest, digest("changed"))
    end

    assert File.read!(dest) == bytes
  end

  test "a missing, linked, oversized, empty or changed file never enters the registry", ctx do
    dest = registry_copy(ctx)
    name = Path.join(ctx.tmp_dir, "candidate.tar")

    reject = fn pin ->
      assert_raise RuntimeError, "missing, invalid or mismatched pinned archive", fn ->
        ArchiveInputs.copy_pinned!(ctx.tmp_dir, dest, pin)
      end

      refute File.exists?(dest)
    end

    reject.(digest("missing"))
    File.write!(name, "")
    reject.(digest(""))
    File.write!(name, "changed")
    reject.(digest("original"))
    File.rm!(name)
    linked = Path.join(ctx.source, "lib/value.ex")
    File.ln_s!(linked, name)
    reject.(digest(File.read!(linked)))
    File.rm!(name)
    oversized = :binary.copy("a", 16 * 1024 * 1024 + 1)
    File.write!(name, oversized)
    reject.(digest(oversized))
  end

  defp registry_copy(ctx) do
    registry = Path.join(ctx.tmp_dir, "tarballs")
    File.mkdir!(registry)
    Path.join(registry, "candidate.tar")
  end

  test "every installed member must match the candidate even after compilation", ctx do
    archive = build(ctx.tmp_dir, ctx.entries)
    manifest = ArchiveInputs.inspect!(:wotex_modbus, archive, ctx.source)
    assert manifest["files"] == length(ctx.entries)
    assert manifest["sha256"] == digest(File.read!(archive))
    assert manifest["members"]["lib/value.ex"] == digest("sample lib/value.ex")
    inputs = %{"wotex_modbus" => manifest}
    dep = Path.join(ctx.tmp_dir, "deps/wotex_modbus")
    File.mkdir_p!(Path.dirname(dep))
    File.cp_r!(ctx.source, dep)
    assert :ok = ArchiveInputs.installed!(ctx.tmp_dir, inputs)
    File.write!(Path.join(dep, ".hex"), "installation marker")
    File.write!(Path.join(dep, "hex_metadata.config"), "package metadata")
    assert :ok = ArchiveInputs.installed!(ctx.tmp_dir, inputs)
    extra = Path.join(dep, "lib/extra.ex")
    File.write!(extra, "additional")

    assert_raise RuntimeError, "installed candidate differs from archive", fn ->
      ArchiveInputs.installed!(ctx.tmp_dir, inputs)
    end

    File.rm!(extra)

    :ok = File.ln_s("value.ex", extra)

    assert_raise RuntimeError, "expected regular files and directories in candidate", fn ->
      ArchiveInputs.installed!(ctx.tmp_dir, inputs)
    end

    File.rm!(extra)
    File.write!(Path.join(dep, "lib/value.ex"), "changed")

    assert_raise RuntimeError, "installed candidate differs from archive", fn ->
      ArchiveInputs.installed!(ctx.tmp_dir, inputs)
    end
  end

  test "a valid checksum cannot hide different or duplicate inputs", ctx do
    for entries <- [
          tl(ctx.entries),
          [{~c"tool.exs", "extra"} | ctx.entries],
          List.keystore(ctx.entries, ~c"NOTICE", 0, {~c"NOTICE", "replaced"}),
          [hd(ctx.entries) | ctx.entries]
        ] do
      archive = build(ctx.tmp_dir, entries)

      assert_raise RuntimeError, fn ->
        ArchiveInputs.inspect!(:wotex_modbus, archive, ctx.source)
      end
    end

    archive = build(ctx.tmp_dir, ctx.entries)
    assert_raise RuntimeError, fn -> ArchiveInputs.inspect!(:wotex_runtime, archive, ctx.source) end
  end

  test "envelope version, checksum and unique member names are mandatory", ctx do
    for change <- [
          fn files -> [{~c"extra", "text"} | files] end,
          fn files -> [hd(files) | files] end,
          fn files -> List.keystore(files, ~c"VERSION", 0, {~c"VERSION", "2"}) end,
          fn files -> List.keystore(files, ~c"CHECKSUM", 0, {~c"CHECKSUM", "stale"}) end
        ] do
      archive = build(ctx.tmp_dir, ctx.entries, change)

      assert_raise RuntimeError, fn ->
        ArchiveInputs.inspect!(:wotex_modbus, archive, ctx.source)
      end
    end
  end

  defp build(dir, entries, update \\ &Function.identity/1) do
    inner = Path.join(dir, "contents.tar.gz")
    outer = Path.join(dir, "candidate.tar")
    :ok = :erl_tar.create(String.to_charlist(inner), entries, [:compressed])
    contents = File.read!(inner)
    metadata = "synthetic metadata"
    checksum = Base.encode16(:crypto.hash(:sha256, ["3", metadata, contents]))

    envelope = [
      {~c"VERSION", "3"},
      {~c"CHECKSUM", checksum},
      {~c"contents.tar.gz", contents},
      {~c"metadata.config", metadata}
    ]

    :ok = :erl_tar.create(String.to_charlist(outer), update.(envelope), [])
    outer
  end

  defp digest(bytes), do: Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
end
