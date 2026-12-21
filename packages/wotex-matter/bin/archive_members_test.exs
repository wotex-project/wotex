Code.require_file("archive_members.exs", __DIR__)
Code.require_file("../test/support/software/manifest.exs", __DIR__)

defmodule Wotex.Matter.Check.ArchiveMembersTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Matter.Check.ArchiveMembers
  alias Wotex.Matter.SoftwareManifest

  @moduletag :tmp_dir

  setup %{tmp_dir: tmp} do
    path = Path.join(tmp, "matter.tar")

    {output, status} =
      System.cmd("mix", ["hex.build", "--output", path],
        env: [{"WOTEX_PATH_DEPS", nil}],
        stderr_to_stdout: true
      )

    assert status == 0, output
    bytes = File.read!(path)
    {:ok, envelope} = :erl_tar.extract({:binary, bytes}, [:memory])

    {:ok, files} =
      :erl_tar.extract({:binary, Map.fetch!(Map.new(envelope), ~c"contents.tar.gz")}, [
        :compressed,
        :memory
      ])

    %{path: path, bytes: bytes, envelope: envelope, files: files}
  end

  test "a pin binds an absolute regular file and the selected package", ctx do
    pin = ArchiveMembers.digest(ctx.bytes)
    assert ArchiveMembers.pinned!(ctx.path, pin) == ctx.bytes
    link = Path.join(ctx.tmp_dir, "link")
    File.ln_s!(ctx.path, link)

    for {path, hash} <- [{ctx.path, pin <> "0"}, {Path.basename(ctx.path), pin}, {link, pin}] do
      assert {:violation, _} = catch_throw(ArchiveMembers.pinned!(path, hash))
    end

    files = ArchiveMembers.verify!(:wotex_matter, ctx.bytes)
    assert map_size(files) == length(ctx.files)
    assert files["mix.lock"] == File.read!("mix.lock")

    for app <- [:wotex, :wotex_runtime] do
      assert {:violation, _} = catch_throw(ArchiveMembers.verify!(app, ctx.bytes))
    end
  end

  test "outer member changes and a broken checksum stop before writing", ctx do
    for entries <- [
          [hd(ctx.envelope) | ctx.envelope],
          tl(ctx.envelope),
          List.keystore(ctx.envelope, ~c"CHECKSUM", 0, {~c"CHECKSUM", "wrong"})
        ] do
      refused(ctx.tmp_dir, tar(ctx.tmp_dir, entries, []))
    end

    refused(ctx.tmp_dir, "invalid")
  end

  test "an updated checksum cannot hide missing, duplicate, altered or extra files", ctx do
    for entries <- [
          [hd(ctx.files) | ctx.files],
          List.keydelete(ctx.files, ~c"mix.lock", 0),
          List.keystore(ctx.files, ~c"README.md", 0, {~c"README.md", "altered"}),
          [{~c"AGENTS.md", "extra"} | ctx.files],
          [{~c"lib/../extra.ex", "extra"} | ctx.files]
        ] do
      refused(ctx.tmp_dir, repack(ctx, entries))
    end
  end

  test "an offline install must match the complete shipped subset of the build", ctx do
    inputs = SoftwareManifest.identity(File.cwd!())["source_files_sha256"]

    for changed <- [
          %{},
          Map.delete(inputs, "mix.lock"),
          Map.delete(inputs, "native/src/bridge_host.cpp"),
          Map.put(inputs, "test/interop/exposed_bridge_test.exs", String.duplicate("0", 64)),
          Map.put(inputs, "lib/unlisted.ex", ArchiveMembers.digest("extra"))
        ] do
      assert {:violation, _} =
               catch_throw(ArchiveMembers.install_build!(ctx.bytes, changed, ctx.tmp_dir))

      refute File.exists?(Path.join(ctx.tmp_dir, "wotex_matter"))
    end

    for name <- ~w(lib/../../outside test//other native/./source) do
      entries = [{String.to_charlist(name), "extra"} | ctx.files]
      bytes = repack(ctx, entries)
      source = Map.put(inputs, name, ArchiveMembers.digest("extra"))

      assert {:violation, _} =
               catch_throw(ArchiveMembers.install_build!(bytes, source, ctx.tmp_dir))

      refute File.exists?(Path.join(ctx.tmp_dir, "wotex_matter"))
    end

    root = ArchiveMembers.install_build!(ctx.bytes, inputs, ctx.tmp_dir)

    for {name, bytes} <- ctx.files do
      assert File.read!(Path.join(root, to_string(name))) == bytes
    end
  end

  defp repack(ctx, entries) do
    payload = tar(ctx.tmp_dir, entries, [:compressed])
    outer = Map.new(ctx.envelope)
    checksum = Base.encode16(:crypto.hash(:sha256, ["3", outer[~c"metadata.config"], payload]))
    updated = %{outer | ~c"CHECKSUM" => checksum, ~c"contents.tar.gz" => payload}
    tar(ctx.tmp_dir, Map.to_list(updated), [])
  end

  defp tar(root, files, options) do
    path = Path.join(root, "fixture.tar")
    :ok = :erl_tar.create(String.to_charlist(path), files, options)
    File.read!(path)
  end

  defp refused(root, bytes) do
    assert {:violation, _} = catch_throw(ArchiveMembers.install!(:wotex_matter, bytes, root))
    refute File.exists?(Path.join(root, "wotex_matter"))
  end
end
