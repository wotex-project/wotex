Code.require_file("archive_members.exs", __DIR__)

defmodule Wotex.Matter.Check.ArchiveMembersTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Matter.Check.ArchiveMembers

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
      payload = tar(ctx.tmp_dir, entries, [:compressed])
      outer = Map.new(ctx.envelope)
      checksum = Base.encode16(:crypto.hash(:sha256, ["3", outer[~c"metadata.config"], payload]))
      updated = %{outer | ~c"CHECKSUM" => checksum, ~c"contents.tar.gz" => payload}
      refused(ctx.tmp_dir, tar(ctx.tmp_dir, Map.to_list(updated), []))
    end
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
