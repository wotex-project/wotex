Code.require_file("../../../bin/occurrence_archive.exs", __DIR__)

defmodule Wotex.Routines.OccurrenceArchiveTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.Check.OccurrenceArchive

  @members [{~c"mix.exs", "fixture"}, {~c"lib/ex_booking.ex", "producer"}]

  setup do
    suffix = Base.url_encode64(:crypto.strong_rand_bytes(16), padding: false)
    dir = Path.join(System.tmp_dir!(), "occurrence-input-" <> suffix)
    File.mkdir!(dir)
    on_exit(fn -> File.rm_rf!(dir) end)
    %{dir: dir, archive: Path.join(dir, "occurrence.tar")}
  end

  test "an inspected snapshot supplies both the producer basis and extracted bytes", c do
    pin = archive(c, @members)
    assert {:ok, nil} = OccurrenceArchive.select([])

    assert {:ok, %{pinned: false, sha256: ^pin}} =
             OccurrenceArchive.select(occurrence_archive: c.archive)

    options = [occurrence_archive: c.archive, occurrence_sha256: pin]
    assert {:ok, %{files: files, sha256: ^pin, pinned: true}} = OccurrenceArchive.select(options)

    File.write!(c.archive, "replaced")
    assert files == @members
    assert {:error, _} = OccurrenceArchive.select(options)
  end

  test "partial, repeated, relative and mismatched pinned inputs never select another source", c do
    pin = archive(c, @members)
    path = c.archive

    for opts <- [
          [occurrence_sha256: pin],
          [occurrence_archive: path, occurrence_archive: path],
          [occurrence_archive: path, occurrence_sha256: pin, occurrence_sha256: pin],
          [occurrence_archive: Path.basename(path), occurrence_sha256: pin],
          [occurrence_archive: path <> ".missing", occurrence_sha256: pin],
          [occurrence_archive: path, occurrence_sha256: String.duplicate("0", 64)],
          [occurrence_archive: path, occurrence_sha256: ""]
        ] do
      assert {:error, _} = OccurrenceArchive.select(opts)
    end
  end

  test "an exact outer digest does not replace envelope, checksum and member checks", c do
    for members <- [
          tl(@members),
          [hd(@members) | @members],
          [{~c"extra/../mix.exs", "alias"} | @members],
          [{~c"nested\\file", "backslash"} | @members]
        ] do
      pin = archive(c, members)

      assert {:error, _} =
               OccurrenceArchive.select(occurrence_archive: c.archive, occurrence_sha256: pin)
    end

    for opts <- [
          [sum: "wrong"],
          [version: "4"],
          [extra: [{~c"OTHER", "extra"}]],
          [extra: [{~c"VERSION", "3"}]]
        ] do
      pin = archive(c, @members, opts)

      assert {:error, _} =
               OccurrenceArchive.select(occurrence_archive: c.archive, occurrence_sha256: pin)
    end

    File.write!(c.archive, "incomplete")
    assert {:error, _} = OccurrenceArchive.select(occurrence_archive: c.archive)
  end

  defp archive(c, members, opts \\ []) do
    payload = Path.join(c.dir, "contents.tar.gz")
    :ok = :erl_tar.create(String.to_charlist(payload), members, [:compressed])
    contents = File.read!(payload)
    metadata = "test-only metadata"
    version = Keyword.get(opts, :version, "3")
    sum = Base.encode16(:crypto.hash(:sha256, [version, metadata, contents]))

    outer =
      [
        {~c"VERSION", version},
        {~c"CHECKSUM", Keyword.get(opts, :sum, sum)},
        {~c"metadata.config", metadata},
        {~c"contents.tar.gz", contents}
      ] ++ Keyword.get(opts, :extra, [])

    :ok = :erl_tar.create(String.to_charlist(c.archive), outer, [])
    :crypto.hash(:sha256, File.read!(c.archive)) |> Base.encode16(case: :lower)
  end
end
