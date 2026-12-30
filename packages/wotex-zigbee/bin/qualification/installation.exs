defmodule Wotex.Zigbee.Check.Qualification.Installation do
  @moduledoc false

  alias Wotex.Zigbee.Check.Qualification.Contract, as: C

  @files ~w(test/support/pty_uart.ex test/support/reporting.exs test/support/znp_pty.py
            test/support/continuity_files.ex test/support/disk_continuity_store.ex
            test/wotex/zigbee/serial_pty_test.exs test/wotex/zigbee/disk_continuity_test.exs
            test/support/qualification/worker.exs)
  @priv "circuits_uart/priv/circuits_uart"
  @limit 16_777_216

  @spec inputs() :: [String.t()]
  def inputs, do: @files

  @spec prepare!(Path.t(), Path.t(), binary()) :: :ok
  def prepare!(workspace, consumer, archive) do
    C.private!(workspace)
    root = Path.join(workspace, "installation")
    C.create!(root)
    commit = clean_commit!()

    for relative <- @files do
      target = Path.join(root, relative)
      File.mkdir_p!(Path.dirname(target))
      File.cp!(Path.join(consumer, relative), target)
    end

    build = Path.join(consumer, "_build/test/lib")

    for app <- ~w(wotex_zigbee circuits_uart) do
      relative = app <> "/ebin"
      File.mkdir_p!(Path.join(root, app))
      File.cp_r!(Path.join(build, relative), Path.join(root, relative))
    end

    File.mkdir!(Path.join(root, "circuits_uart/priv"))
    File.cp!(Path.join(build, @priv), Path.join(root, @priv))
    File.chmod!(Path.join(root, @priv), 0o700)
    C.write!(Path.join(root, "archive.tar"), archive)
    manifest = measure!(root, commit)
    ^commit = clean_commit!()
    data = C.encode(manifest)
    C.write!(Path.join(workspace, "installation.json"), data)
    IO.puts("installation_sha256=#{C.digest(data)}")
    :ok
  end

  defp clean_commit! do
    {"", 0} = System.cmd("git", ["status", "--porcelain", "--untracked-files=all", "--", "."])
    {head, 0} = System.cmd("git", ["rev-parse", "HEAD"])
    String.trim(head)
  end

  @spec verify!(Path.t()) :: map()
  def verify!(workspace) do
    C.private!(workspace)
    root = Path.join(workspace, "installation")
    C.private!(root)
    data = C.read!(Path.join(workspace, "installation.json"))
    manifest = C.decode(data)
    ^data = C.encode(measure!(root, manifest["source_commit"]))
    manifest
  end

  defp measure!(root, commit) do
    for relative <- @files do
      true = C.read!(Path.join(root, relative), @limit) == C.read!(Path.expand(relative), @limit)
    end

    runner = ~w(bin/qualify.exs bin/check_archive.exs bin/archive_members.exs mix.lock mix.exs)

    sources =
      runner ++ Path.wildcard("bin/qualification/*.exs") ++ Path.wildcard("lib/**/*.ex") ++ @files

    %{
      "version" => 1,
      "source_commit" => commit,
      "archive_sha256" => hash(root, "archive.tar"),
      "driver_sha256" => hash(root, @priv),
      "runtime_sha256" => runtime(),
      "runner_sha256" => aggregate(File.cwd!(), sources),
      "peer_sha256" => hash(root, "test/support/znp_pty.py"),
      "reader_sha256" => hash(root, "test/support/reporting.exs"),
      "adapter_sha256" => hash(root, "test/support/pty_uart.ex"),
      "installed_sha256" => aggregate(root, files(root, ""))
    }
  end

  defp files(root, prefix) do
    names = File.ls!(Path.join(root, prefix))
    true = length(names) <= 256

    Enum.flat_map(names, fn name ->
      relative = Path.join(prefix, name)

      case File.lstat!(Path.join(root, relative)).type do
        :directory when byte_size(relative) <= 128 -> files(root, relative)
        :regular -> [relative]
      end
    end)
  end

  defp runtime do
    inputs =
      for tool <- ~w(elixir python3) do
        path = System.find_executable(tool)
        {tool, C.digest(File.read!(path))}
      end

    {inputs, System.version(), :erlang.system_info(:system_version), :os.type(), :os.version(),
     :erlang.system_info(:system_architecture)}
    |> :erlang.term_to_binary([:deterministic])
    |> C.digest()
  end

  defp aggregate(root, paths) do
    paths
    |> Enum.sort()
    |> Enum.map(&[&1, 0, hash(root, &1), 0])
    |> C.digest()
  end

  defp hash(root, relative), do: C.digest(C.read!(Path.join(root, relative), @limit))
end
