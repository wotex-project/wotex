defmodule Wotex.Streams.Check.Archive do
  @moduledoc """
  Builds the exact package archive, inspects its members, and exercises it
  through two isolated Mix consumers with no live source path dependency.
  """

  @prefix "wotex-streams-archive."
  @required ~w(.formatter.exs CHANGELOG.md LICENSE NOTICE README.md usage-rules.md mix.exs)
  @forbidden ~r{(^|/)(\.check\.exs|\.agents|\.claude|\.codex|\.git|\.github|AGENTS\.md|CLAUDE\.md|bin|cover|deps|doc|docs|mix\.lock|test|_build)(/|$)}

  @spec main() :: :ok
  def main do
    workspace =
      Path.join(System.tmp_dir!(), @prefix <> Base.url_encode64(:crypto.strong_rand_bytes(16)))

    File.mkdir!(workspace)

    try do
      archive = Path.join(workspace, "wotex_streams-0.1.0.tar")
      run!("mix", ["hex.build", "--output", archive], File.cwd!(), release_env())
      contents = inspect_archive!(archive)
      extracted = Path.join(workspace, "extracted")
      File.mkdir_p!(extracted)

      :ok =
        :erl_tar.extract({:binary, contents}, [:compressed, {:cwd, String.to_charlist(extracted)}])

      for name <- ~w(rtp waveform) do
        consumer = Path.join(workspace, name)
        write_consumer!(consumer, extracted, name)
        run!("mix", ["deps.get"], consumer, release_env())
        run!("mix", ["test", "--warnings-as-errors"], consumer, release_env())
        IO.puts("#{name} consumer sha256=#{digest("test/support/#{name}_consumer.exs")}")
      end

      IO.puts("wotex_streams archive sha256=#{digest(archive)}")
      :ok
    after
      File.rm_rf!(workspace)
    end
  end

  defp inspect_archive!(archive) do
    {:ok, outer} = :erl_tar.extract(String.to_charlist(archive), [:memory])
    {_, contents} = List.keyfind(outer, ~c"contents.tar.gz", 0)
    {:ok, members} = :erl_tar.extract({:binary, contents}, [:compressed, :memory])
    names = Enum.map(members, fn {name, _} -> List.to_string(name) end)

    Enum.each(@required ++ ["lib/wotex/streams.ex"], fn path ->
      unless path in names, do: raise("archive is missing #{path}")
    end)

    if Enum.any?(names, fn path ->
         Path.type(path) == :absolute or ".." in Path.split(path) or
           Regex.match?(@forbidden, path)
       end) do
      raise "archive contains an unsafe or development-only member"
    end

    expected =
      @required ++ Path.wildcard("lib/**/*.ex") ++ Path.wildcard("priv/{schemas,vectors}/*")

    unless Enum.sort(expected) == Enum.sort(names), do: raise("unexpected archive inventory")

    for {name, bytes} <- members do
      unless File.read!(name) == bytes, do: raise("changed archive member")
    end

    contents
  end

  defp write_consumer!(consumer, extracted, name) do
    File.mkdir_p!(Path.join(consumer, "test"))

    if name == "rtp" do
      # Derive the three registration identities from the inspected inputs,
      # before compiling the reader in the independent consumer.
      implementation =
        for path <- ~w(rtp.ex rtp/packet.ex rtp/receiver.ex) do
          File.read!(Path.join([extracted, "lib/wotex/streams", path]))
        end

      identities = %{
        "implementation" => :sha256 |> :crypto.hash(implementation) |> Base.encode16(case: :lower),
        "schema" => digest(Path.join(extracted, "priv/schemas/rtp.json")),
        "vectors" => digest(Path.join(extracted, "priv/vectors/rtp.json"))
      }

      File.write!(Path.join(consumer, "test/inputs.json"), JSON.encode!(identities))
    end

    File.write!(Path.join(consumer, "mix.exs"), """
    defmodule WotexStreamsArchiveConsumer.MixProject do
      use Mix.Project
      def project do
        [app: :wotex_streams_archive_consumer, version: "0.0.0", elixir: "~> 1.18",
         deps: [{:wotex_streams, path: #{inspect(extracted)}}]]
      end
      def application, do: [extra_applications: []]
    end
    """)

    File.write!(Path.join(consumer, "test/test_helper.exs"), "ExUnit.start()\n")

    File.cp!("test/support/#{name}_consumer.exs", Path.join(consumer, "test/#{name}_test.exs"))

    File.write!(Path.join(consumer, "test/consumer_test.exs"), """
    defmodule WotexStreamsArchiveConsumerTest do
      @moduledoc false

      use ExUnit.Case
      alias Wotex.Streams.{Control, Descriptor, Frame, Limits, Status}

      test "a passive archive consumer can validate the complete sample" do
        beam = Wotex.Streams |> :code.which() |> List.to_string() |> Path.expand()
        assert String.starts_with?(beam, Path.expand("_build") <> "/")
        refute Code.ensure_loaded?(ExCoveralls)
        assert Application.load(:wotex_streams) in [:ok, {:error, {:already_loaded, :wotex_streams}}]
        assert Application.spec(:wotex_streams, :mod) in [nil, [], :undefined]
        path = Application.app_dir(:wotex_streams, "priv/vectors/session.json")
        v = JSON.decode!(File.read!(path))
        assert {:ok, limits} = Limits.new(v["limits"])
        assert {:ok, description} = Descriptor.new(v["descriptor"], limits)
        frame = Map.put(v["frame"], "payload", Base.decode16!(v["payload_hex"]))
        assert {:ok, ^frame} = Frame.new(frame, description, limits)
        assert {:ok, _} = Status.new(v["status"], description, limits)
        assert {:ok, _} = Control.new(v["control"], limits)
        assert {:error, _} = Frame.new(Map.put(frame, "payload", nil), description, limits)
      end
    end
    """)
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

    [{"MIX_ENV", "test"} | Enum.map(scrub, &{&1, nil})]
  end

  defp digest(path) do
    :sha256 |> :crypto.hash(File.read!(path)) |> Base.encode16(case: :lower)
  end
end

Wotex.Streams.Check.Archive.main()
