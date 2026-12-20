defmodule Wotex.UDP.ArchiveTest do
  @moduledoc false

  use ExUnit.Case, async: true

  @script Path.expand("bin/check_archive.exs")
  @candidate Path.expand("mix.exs")
  @pin String.duplicate("0", 64)

  setup do
    # Distinct toolchains can run the same suite from the same checkout.
    suffix = Base.url_encode64(:crypto.strong_rand_bytes(16), padding: false)
    directory = Path.join(System.tmp_dir!(), "wotex-udp-pin-test-" <> suffix)
    File.mkdir!(directory)
    on_exit(fn -> File.rm_rf!(directory) end)
    %{tmp_dir: directory}
  end

  test "incomplete or relative archive selection cannot trigger a local build", %{tmp_dir: dir} do
    for check <- ~w(--linux-interfaces --linux-permissions --linux-links),
        args <- [
          [check],
          [check, "--archive", @candidate],
          [check, "--archive", "relative.tar", "--sha256", @pin],
          [check, "--linux-drops"]
        ] do
      assert refusal(dir, args) =~ "expected --archive ABSOLUTE_PATH --sha256 DIGEST"
    end

    for args <- [
          ["--archive", @candidate],
          ["--archive", "relative.tar", "--sha256", @pin],
          ["--sha256", @pin]
        ] do
      assert refusal(dir, args) =~ "expected --archive ABSOLUTE_PATH --sha256 DIGEST"
    end
  end

  test "the selected bytes must match the pin before archive parsing", %{tmp_dir: dir} do
    assert refusal(dir, ["--archive", @candidate, "--sha256", @pin]) =~
             "archive SHA-256 mismatch"

    for check <- ~w(--linux-interfaces --linux-permissions --linux-links) do
      assert refusal(dir, [check, "--archive", @candidate, "--sha256", @pin]) =~
               "archive SHA-256 mismatch"
    end

    digest = Base.encode16(:crypto.hash(:sha256, File.read!(@candidate)), case: :lower)
    assert refusal(dir, ["--archive", @candidate, "--sha256", digest]) =~ "invalid Hex archive"
  end

  test "a matching outer pin cannot replace the Hex checksum or package inventory", %{tmp_dir: dir} do
    contents = Path.join(dir, "contents.tar.gz")
    archive = Path.join(dir, "package.tar")

    :ok =
      :erl_tar.create(String.to_charlist(contents), [{~c"mix.exs", "incomplete"}], [:compressed])

    body = File.read!(contents)
    metadata = "fixture"
    checksum = Base.encode16(:crypto.hash(:sha256, ["3", metadata, body]))

    for {sum, reason} <- [
          {@pin, "invalid Hex archive checksum"},
          {checksum, "archive is missing"}
        ] do
      entries = [
        {~c"VERSION", "3"},
        {~c"metadata.config", metadata},
        {~c"CHECKSUM", sum},
        {~c"contents.tar.gz", body}
      ]

      :ok = :erl_tar.create(String.to_charlist(archive), entries, [])
      pin = Base.encode16(:crypto.hash(:sha256, File.read!(archive)), case: :lower)
      assert refusal(dir, ["--archive", archive, "--sha256", pin]) =~ reason
    end
  end

  defp refusal(directory, args) do
    before_call = File.ls!(directory) |> Enum.sort()

    {output, status} =
      System.cmd("elixir", [@script | args],
        cd: directory,
        env: [{"TMPDIR", directory}],
        stderr_to_stdout: true
      )

    assert status != 0
    refute output =~ "Building wotex_udp"
    assert Enum.sort(File.ls!(directory)) == before_call
    output
  end
end
