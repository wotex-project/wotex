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
