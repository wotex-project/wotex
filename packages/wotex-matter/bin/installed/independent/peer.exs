defmodule InstalledBridge.Peer do
  @moduledoc false

  alias InstalledBridge.Admission

  @root "/peer"
  @node "/peer/runtime/node"
  @entry "/peer/candidate/controller.mjs"
  @node_pin "6ed25b3b5f44fc7cc4802bd4e71535b0a55a0b693f4d60c7f134b0ee06042a33"
  @atomic_pin "107ab9f7661a1c47cddfb5cd1def99ec537a50a9a537fbe38cdde1b34b8ba280"

  @doc "Measures the complete offline controller installation before it can run."
  @spec identity!() :: String.t()
  def identity! do
    :ok = Admission.read_only!(@root)
    ["candidate", "runtime"] = Enum.sort(File.ls!(@root))
    ["libatomic.so.1", "node"] = Enum.sort(File.ls!("/peer/runtime"))

    {state, count, _} = walk(@root, {:crypto.hash_init(:sha256), 0, 0}, 0)
    true = count == 27_518
    @node_pin = Admission.digest(@node)
    @atomic_pin = Admission.digest("/peer/runtime/libatomic.so.1")

    for file <- ~w(controller.mjs package.json package-lock.json) do
      expected = Admission.digest(Path.join(__DIR__, file))
      ^expected = Admission.digest(Path.join("/peer/candidate", file))
    end

    state
    |> :crypto.hash_final()
    |> Base.encode16(case: :lower)
  end

  # Measure directories and every regular file, including npm's hidden lock.
  defp walk(path, {state, count, total}, depth) when depth <= 32 do
    %{type: :directory, mode: mode} = File.lstat!(path)
    0o555 = Bitwise.band(mode, 0o7777)
    state = :crypto.hash_update(state, [path, 0, "directory", 0])
    names = Enum.sort(File.ls!(path))
    true = length(names) <= 8192

    Enum.reduce(names, {state, count, total}, fn name, acc ->
      child = Path.join(path, name)
      true = byte_size(child) <= 1024

      case File.lstat!(child) do
        %{type: :directory} -> walk(child, acc, depth + 1)
        %{type: :regular, links: 1} = stat -> measure(child, stat, acc)
      end
    end)
  end

  defp measure(path, stat, {state, count, total}) do
    true = count < 27_518 and stat.size <= 167_772_160 and total + stat.size <= 536_870_912
    mode = if path == @node, do: 0o555, else: 0o444
    ^mode = Bitwise.band(stat.mode, 0o7777)
    data = [path, 0, Admission.digest(path), 0]
    {:crypto.hash_update(state, data), count + 1, total + stat.size}
  end

  @doc "Starts one local controller with private state and a bounded lifetime."
  @spec start!() :: port()
  def start!, do: spawn_peer("/run/controller", [], 65, 64)

  @doc "Opens or resumes one private store for a reviewed multi-fabric case."
  @spec start!(String.t(), String.t(), pos_integer(), 1 | 2) :: port()
  def start!(id, who, generation, store)
      when who in ["a", "b"] and generation in 1..3 and store in [1, 2] do
    home = "/run/controllers/#{who}-#{store}"
    spawn_peer(home, [id, who, to_string(generation)], 180, 4096)
  end

  defp spawn_peer(home, arguments, timeout, limit) do
    File.mkdir_p!(home)
    File.chmod!(home, 0o700)

    env =
      Map.merge(Map.new(System.get_env(), fn {name, _} -> {name, false} end), %{
        "HOME" => home,
        "TMPDIR" => home,
        "PATH" => "/usr/bin:/bin",
        "LANG" => "C.UTF-8",
        "LD_LIBRARY_PATH" => "/peer/runtime"
      })

    Port.open({:spawn_executable, "/usr/bin/timeout"}, [
      :binary,
      :exit_status,
      :use_stdio,
      :stderr_to_stdout,
      line: limit,
      args: ["--kill-after=2", to_string(timeout), @node, @entry | arguments],
      cd: home,
      env:
        Enum.map(env, fn {name, value} ->
          {String.to_charlist(name), value && String.to_charlist(value)}
        end)
    ])
  end
end
