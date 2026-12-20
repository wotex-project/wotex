defmodule Wotex.UDP.Check.Archive do
  @moduledoc """
  Builds a package archive or reads an explicitly pinned archive and exercises it
  through an isolated Mix consumer with no live source path dependency.
  """

  @prefix "wotex-udp-archive."
  @required ~w(.formatter.exs CHANGELOG.md LICENSE NOTICE README.md usage-rules.md mix.exs)
  @forbidden ~r{(^|/)(\.check\.exs|\.agents|\.claude|\.codex|\.git|\.github|AGENTS\.md|CLAUDE\.md|bin|cover|deps|doc|docs|mix\.lock|test|_build)(/|$)}

  @ordinary_checks 10
  @linux_checks %{
    "--linux-interfaces" => {"interface", 19},
    "--linux-permissions" => {"permission", 2},
    "--linux-links" => {"link", 5}
  }

  @spec main() :: :ok
  def main do
    workspace =
      Path.join(System.tmp_dir!(), @prefix <> Base.url_encode64(:crypto.strong_rand_bytes(16)))

    File.mkdir!(workspace)

    try do
      {args, observe, extra} = selection(System.argv())
      bytes = read_archive!(args, workspace)
      members = inspect_archive!(bytes)
      extracted = Path.join(workspace, "extracted")

      # Only write the regular files already compared with this checkout.
      for {name, content} <- members do
        target = Path.join(extracted, List.to_string(name))
        File.mkdir_p!(Path.dirname(target))
        File.write!(target, content, [:exclusive])
      end

      consumer = Path.join(workspace, "consumer")
      write_consumer!(consumer, extracted)

      expected = install_extra!(consumer, extra)

      run!("mix", ["deps.get"], consumer, release_env())
      env = [{"WOTEX_UDP_LINUX_DROPS", observe} | release_env()]
      run!("mix", ["test", "--no-start", "--warnings-as-errors"], consumer, env)

      unless File.read!(Path.join(consumer, "suite-count")) == expected,
        do: raise("incomplete UDP suite")

      IO.puts("UDP burst " <> File.read!(Path.join(consumer, "burst.json")))
      IO.puts("UDP consumer sha256=#{digest("test/support/archive_consumer.exs")}")
      IO.puts("wotex_udp archive sha256=#{sha256(bytes)}")
      :ok
    after
      File.rm_rf!(workspace)
    end
  end

  defp selection([check, "--archive", path, "--sha256", pin])
       when is_map_key(@linux_checks, check),
       do: {["--archive", path, "--sha256", pin], nil, Map.fetch!(@linux_checks, check)}

  defp selection(["--linux-drops" | args]), do: {args, "1", nil}
  defp selection(args), do: {args, nil, nil}

  defp install_extra!(_, nil), do: Integer.to_string(@ordinary_checks)

  defp install_extra!(consumer, {name, additional}) do
    path = "test/support/#{name}_consumer.exs"
    File.cp!(path, Path.join(consumer, "test/#{name}_test.exs"))
    IO.puts("UDP #{name} consumer sha256=#{digest(path)}")
    Integer.to_string(@ordinary_checks + additional)
  end

  defp read_archive!([], workspace) do
    path = Path.join(workspace, "wotex_udp-0.1.0.tar")
    run!("mix", ["hex.build", "--output", path], File.cwd!(), release_env())
    File.read!(path)
  end

  defp read_archive!(["--archive", path, "--sha256", pin], _) do
    unless Path.type(path) == :absolute, do: invalid_arguments!()
    bytes = File.read!(path)
    unless sha256(bytes) == pin, do: raise("archive SHA-256 mismatch")
    bytes
  end

  defp read_archive!(_, _), do: invalid_arguments!()
  defp invalid_arguments!, do: raise("expected --archive ABSOLUTE_PATH --sha256 DIGEST")

  defp inspect_archive!(bytes) do
    outer = files!(bytes, [])
    expected = ~w(CHECKSUM VERSION contents.tar.gz metadata.config)c

    unless Enum.sort(Enum.map(outer, &elem(&1, 0))) == expected,
      do: raise("invalid Hex archive inventory")

    %{
      ~c"CHECKSUM" => checksum,
      ~c"VERSION" => "3",
      ~c"metadata.config" => metadata,
      ~c"contents.tar.gz" => contents
    } = Map.new(outer)

    unless Base.encode16(:crypto.hash(:sha256, ["3", metadata, contents])) == checksum,
      do: raise("invalid Hex archive checksum")

    members = files!(contents, [:compressed])
    names = Enum.map(members, fn {name, _} -> List.to_string(name) end)

    Enum.each(@required ++ ["lib/wotex/udp.ex"], fn path ->
      unless path in names, do: raise("archive is missing #{path}")
    end)

    if Enum.any?(names, fn path ->
         Path.type(path) == :absolute or ".." in Path.split(path) or
           Regex.match?(@forbidden, path)
       end) do
      raise "archive contains an unsafe or development-only member"
    end

    expected = @required ++ Path.wildcard("lib/**/*.ex")
    unless Enum.sort(expected) == Enum.sort(names), do: raise("unexpected archive inventory")

    for {name, bytes} <- members do
      unless File.read!(name) == bytes, do: raise("changed archive member")
    end

    IO.puts("UDP archive members verified=#{length(members)}")
    members
  end

  defp files!(bytes, options) do
    archive = {:binary, bytes}

    with {:ok, entries} <- :erl_tar.table(archive, [:verbose | options]),
         true <- Enum.all?(entries, &(elem(&1, 1) == :regular)),
         {:ok, files} <- :erl_tar.extract(archive, [:memory | options]) do
      files
    else
      _ -> raise "invalid Hex archive"
    end
  end

  defp write_consumer!(consumer, extracted) do
    File.mkdir_p!(Path.join(consumer, "test"))

    File.write!(Path.join(consumer, "mix.exs"), """
    defmodule WotexUDPArchiveConsumer.MixProject do
      use Mix.Project
      def project do
        [app: :wotex_udp_archive_consumer, version: "0.0.0", elixir: "~> 1.18",
         deps: [{:wotex_udp, path: #{inspect(extracted)}}]]
      end
      def application, do: [extra_applications: []]
    end
    """)

    File.write!(Path.join(consumer, "test/test_helper.exs"), """
    ExUnit.start(seed: 0, max_cases: 1)
    ExUnit.after_suite(fn
      %{total: total, failures: 0, skipped: 0, excluded: 0} ->
        File.write!("suite-count", Integer.to_string(total))
      _ -> :ok
    end)
    """)

    File.cp!("test/support/archive_consumer.exs", Path.join(consumer, "test/consumer_test.exs"))
  end

  defp run!(command, arguments, directory, environment) do
    {_output, status} =
      System.cmd(command, arguments,
        cd: directory,
        env: environment,
        into: IO.stream(),
        stderr_to_stdout: true
      )

    unless status == 0, do: raise("#{command} #{Enum.join(arguments, " ")} failed")
  end

  defp release_env do
    scrub =
      ~w(WOTEX_PATH_DEPS MIX_PATH ERL_LIBS MIX_BUILD_PATH MIX_BUILD_ROOT MIX_DEPS_PATH MIX_EXS MIX_TARGET)

    [{"MIX_ENV", "test"}, {"HEX_OFFLINE", "1"} | Enum.map(scrub, &{&1, nil})]
  end

  defp digest(path) do
    path |> File.read!() |> sha256()
  end

  defp sha256(bytes) do
    :sha256 |> :crypto.hash(bytes) |> Base.encode16(case: :lower)
  end
end

Wotex.UDP.Check.Archive.main()
