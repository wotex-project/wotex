defmodule Wotex.BLE.Check.Provisioned.Identity do
  @moduledoc false

  alias Wotex.BLE.Check.Provisioned.Deployment

  @root "/consumer/_build/prod/lib/"
  @guardian "/opt/ble/output/bin/wotex-ble-guardian"
  @apps [:wotex, :wotex_runtime, :wotex_ble]
  @mounts ~w(/consumer /decision /in /run/b06)

  @spec begin!(:pin | :updates) :: pid()
  def begin!(mode \\ :pin) do
    "/consumer" = File.cwd!()
    :ok = readonly!(mode)
    true = Enum.all?(~w(deps _build extracted), &File.dir?/1)
    nil = System.get_env("WOTEX_PATH_DEPS")
    {:error, :enoent} = File.lstat(".git")
    observer = spawn_link(fn -> count(0) end)
    :erlang.trace(:new_ports, true, [:ports, {:tracer, observer}])

    for {app, module} <- [
          {:wotex, Wotex.ThingDescription},
          {:wotex_runtime, Wotex.Runtime},
          {:wotex_ble, Wotex.BLE}
        ] do
      {:module, ^module} = Code.ensure_loaded(module)
      directory = @root <> Atom.to_string(app) <> "/ebin"
      true = Path.dirname(to_string(:code.which(module))) == directory
    end

    started = Enum.map(Application.started_applications(), &elem(&1, 0))
    false = Enum.any?(@apps, &(&1 in started))
    observer
  end

  defp readonly!(mode) do
    required = if mode == :updates, do: ["/authority" | @mounts], else: @mounts
    children = Enum.map(required, &(&1 <> "/"))

    mounts =
      for line <- File.stream!("/proc/self/mountinfo"),
          [_, _, _, _, path, options | _] = String.split(line),
          path in required or String.starts_with?(path, children) do
        true = "ro" in String.split(options, ",")
        path
      end

    ^required = Enum.sort(mounts)
    :ok
  end

  @spec installed!() :: map()
  def installed! do
    apps = Enum.sort(File.ls!(@root))
    ~w(bluez_consumer decimal ex_json_schema jason telemetry wotex wotex_ble wotex_runtime) = apps
    modules = Path.wildcard(@root <> "*/ebin/*.beam")
    true = length(modules) > 0

    records =
      for file <- Enum.sort(modules) do
        %{type: :regular, size: size, inode: inode, mtime: time} = File.lstat!(file, time: :posix)
        true = size in 1..16_777_216
        [[file, 0, Deployment.digest(File.read!(file)), 0], "#{inode}:#{time}", 0]
      end

    %{
      modules: length(modules),
      modules_sha256: Deployment.digest(Enum.map(records, &hd/1)),
      installation_sha256: Deployment.digest(records),
      lock_sha256: Deployment.digest(File.read!("mix.lock"))
    }
  end

  @spec openings!(pid(), non_neg_integer()) :: :ok
  def openings!(observer, expected) do
    delivered = :erlang.trace_delivered(:all)

    receive do
      {:trace_delivered, :all, ^delivered} -> :ok
    after
      2000 -> raise "port observation deadline"
    end

    send(observer, {:sample, self(), delivered})

    receive do
      {^delivered, actual} -> ^expected = actual
    after
      2000 -> raise "port observer did not report"
    end

    :ok
  end

  @spec finish!(pid()) :: :ok
  def finish!(observer) do
    :erlang.trace(:new_ports, false, [:ports])
    monitor = Process.monitor(observer)
    send(observer, :finish)

    receive do
      {:DOWN, ^monitor, :process, ^observer, :normal} -> :ok
    after
      2000 -> raise "port observer survived"
    end
  end

  # Keep Port events out of the measured notification receiver's mailbox.
  defp count(n) do
    receive do
      {:trace, _, :open, _, :tcp_inet} ->
        count(n)

      {:trace, _, :open, _, name} ->
        @guardian = to_string(name)
        count(n + 1)

      {:trace, _, _, _} ->
        count(n)

      {:sample, caller, reference} ->
        send(caller, {reference, n})
        count(0)

      :finish when n == 0 ->
        :ok
    end
  end
end
