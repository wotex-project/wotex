defmodule WotexLabWorkbench.Test.Collector do
  @moduledoc false

  use GenServer

  alias WotexLabWorkbench.Test.ChildEnvironment

  @expected Path.join(__DIR__, "expected.json")
  @template Path.join(__DIR__, "prometheus.yml")

  @doc "Reads the pinned binaries, peer identity and metric names."
  @spec expected() :: map()
  def expected, do: Jason.decode!(File.read!(@expected))

  @doc "Allocates private scrape and write credentials, adding a reader only for dashboards."
  @spec credentials() :: map()
  @spec credentials(:agent | :dashboard) :: map()
  def credentials(profile \\ :agent) do
    root = Path.join(System.tmp_dir!(), "lab-metrics-" <> secret())
    File.mkdir!(root)
    File.chmod!(root, 0o700)
    ExUnit.Callbacks.on_exit(fn -> File.rm_rf!(root) end)
    writer = secret()
    private!(Path.join(root, "writer.token"), writer)
    credentials = %{root: root, writer: writer, token: secret()}

    case profile do
      :agent ->
        credentials

      :dashboard ->
        users = Path.join(root, "users")
        reader = secret()
        private!(users, "writer=#{writer}\nreader=#{reader}\n")
        Map.merge(credentials, %{users: users, reader: reader})
    end
  end

  @doc "Starts the protected Workbench scrape listener for this test."
  @spec listener(map()) :: pos_integer()
  def listener(credentials) do
    options = [port: 0, token_digest: :crypto.hash(:sha256, credentials.token)]

    ExUnit.Callbacks.start_supervised!(
      {WotexLabWorkbench.Observability.Supervisor, scrape: options, external_collector: true}
    )

    {:ok, {{127, 0, 0, 1}, port}} =
      ThousandIsland.listener_info(WotexLabWorkbench.Observability.Scrape)

    port
  end

  @doc "Starts the verified agent and monitors its owner through shutdown."
  @spec start(map(), non_neg_integer()) :: {pid(), String.t()}
  @spec start(map(), non_neg_integer(), pid()) :: {pid(), String.t()}
  def start(cohort, scrape_port, owner \\ self()) do
    %{credentials: credentials, write_url: url} = cohort
    rotate(credentials, true)
    port = local_port()
    {:ok, pid} = GenServer.start(__MODULE__, {owner, credentials.root, scrape_port, url, port})

    ExUnit.Callbacks.on_exit(fn ->
      stop(pid)
      {:error, :econnrefused} = :gen_tcp.connect({127, 0, 0, 1}, port, [], 500)
    end)

    {pid, "http://127.0.0.1:#{port}"}
  end

  @doc "Atomically replaces the scrape credential for refusal or recovery."
  @spec rotate(map(), boolean()) :: :ok
  def rotate(credentials, authorized?) do
    path = Path.join(credentials.root, "scrape.token")
    private!(path <> ".next", if(authorized?, do: credentials.token, else: secret()))
    File.rename!(path <> ".next", path)
  end

  @doc "Stops one local agent and waits for process exit."
  @spec stop(pid()) :: :ok
  def stop(pid) do
    if Process.alive?(pid), do: GenServer.stop(pid, :normal, 7_000)
    :ok
  catch
    :exit, {reason, _} when reason in [:normal, :noproc] -> :ok
  end

  @doc "Selects an ephemeral loopback port for the agent."
  @spec local_port() :: pos_integer()
  def local_port do
    {:ok, socket} = :gen_tcp.listen(0, ip: {127, 0, 0, 1}, active: false)
    {:ok, {_, port}} = :inet.sockname(socket)
    :ok = :gen_tcp.close(socket)
    port
  end

  @impl GenServer
  def init({owner, root, scrape_port, destination, port}) do
    monitor = Process.monitor(owner)
    executable = verified_binary!()
    %URI{scheme: "http", host: "127.0.0.1", port: target} = URI.parse(destination)
    true = destination == "http://127.0.0.1:#{target}/v1/prometheus/write"

    config =
      @template
      |> File.read!()
      |> String.replace("127.0.0.1:19090", "127.0.0.1:#{scrape_port}")
      |> String.replace("127.0.0.1:14000", "127.0.0.1:#{target}")

    private!(Path.join(root, "prometheus.next"), config)
    File.rename!(Path.join(root, "prometheus.next"), Path.join(root, "prometheus.yml"))

    args = [
      "--agent",
      "--config.file=prometheus.yml",
      "--web.listen-address=127.0.0.1:#{port}",
      "--storage.agent.path=wal",
      "--storage.agent.retention.max-time=15m",
      "--storage.remote.flush-deadline=1s",
      "--log.level=error"
    ]

    env = ChildEnvironment.scrubbed() ++ [{"GOMEMLIMIT", "768MiB"}, {"GOMAXPROCS", "2"}]

    env =
      for {key, value} <- env,
          do: {String.to_charlist(key), if(value, do: String.to_charlist(value), else: false)}

    child =
      Port.open({:spawn_executable, executable}, [
        :binary,
        :exit_status,
        :stderr_to_stdout,
        {:line, 4096},
        cd: root,
        args: args,
        env: env
      ])

    {:os_pid, os_pid} = Port.info(child, :os_pid)
    Process.send_after(self(), :budget, 1_000)
    {:ok, %{child: child, os_pid: os_pid, monitor: monitor, root: root}}
  end

  @impl GenServer
  def handle_info({:DOWN, ref, :process, _, _}, %{monitor: ref} = state),
    do: {:stop, :normal, state}

  def handle_info({child, {:data, _}}, %{child: child} = state), do: {:noreply, state}

  def handle_info({child, {:exit_status, _}}, %{child: child} = state),
    do: {:stop, :collector_exit, state}

  def handle_info(:budget, state) do
    {output, 0} =
      System.cmd("ps", ["-o", "rss=", "-p", to_string(state.os_pid)],
        env: ChildEnvironment.scrubbed()
      )

    true = String.to_integer(String.trim(output)) <= 1_048_576
    {size, 0} = System.cmd("du", ["-sk", state.root], env: ChildEnvironment.scrubbed())
    true = String.to_integer(hd(String.split(size))) <= 1_048_576
    Process.send_after(self(), :budget, 1_000)
    {:noreply, state}
  end

  @impl GenServer
  def terminate(_, %{child: child, os_pid: pid}) do
    if Port.info(child, :os_pid) == {:os_pid, pid} do
      System.cmd("kill", ["-TERM", to_string(pid)], env: ChildEnvironment.scrubbed())

      receive do
        {^child, {:exit_status, _}} -> :ok
      after
        4_000 ->
          if Port.info(child, :os_pid) == {:os_pid, pid},
            do: System.cmd("kill", ["-KILL", to_string(pid)], env: ChildEnvironment.scrubbed())

          raise "collector did not stop gracefully"
      end
    end

    :ok
  end

  defp verified_binary! do
    path = System.fetch_env!("WOTEX_LAB_PROMETHEUS")
    ^path = Path.expand(path)
    %{type: :regular} = File.lstat!(path)

    platform =
      case {:os.type(), to_string(:erlang.system_info(:system_architecture))} do
        {{:unix, :darwin}, "aarch64" <> _} -> "darwin-arm64"
        {{:unix, :linux}, "x86_64" <> _} -> "linux-amd64"
      end

    pin = expected()["binaries"][platform]
    ^pin = Base.encode16(:crypto.hash(:sha256, File.read!(path)), case: :lower)
    path
  end

  defp secret, do: Base.url_encode64(:crypto.strong_rand_bytes(32), padding: false)

  defp private!(path, data) do
    File.write!(path, data, [:exclusive])
    File.chmod!(path, 0o400)
  end
end
