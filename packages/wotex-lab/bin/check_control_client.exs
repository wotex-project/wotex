Code.require_file("support/archive_repository.exs", __DIR__)
Code.require_file("support/client_archive.exs", __DIR__)
Code.require_file("support/typescript_client.exs", __DIR__)

defmodule Wotex.Lab.Check.ControlClient do
  @moduledoc false

  alias Wotex.Lab.Check.{ArchiveRepository, ChildEnvironment, ClientArchive, TypeScriptClient}
  alias WotexLabWorkbench.{Room, Sessions}
  alias WotexLabWorkbenchWeb.Endpoint

  @app :wotex_lab_workbench
  @root Path.expand("..", __DIR__)
  @loopback {127, 0, 0, 1}

  @spec run!(Path.t()) :: :ok
  def run!(archive) do
    Path.type(archive) == :absolute || raise "expected an absolute archive path"
    config = test_config!()
    revision = ArchiveRepository.revision(@root)
    true = Regex.match?(~r/\A[0-9a-f]{40}\z/, revision)
    generated = TypeScriptClient.project!(@root, revision)
    client = Path.join(@root, "clients/typescript")
    TypeScriptClient.check_source!(client, generated)
    :ok = ClientArchive.check!(archive, client, generated, &check_host!(&1, config))
    IO.puts("The installed client exercised all nine HTTP operations in isolated rooms")
  end

  defp test_config! do
    (Mix.env() == :test and Mix.Project.config()[:app] == @app) ||
      raise "run from the Workbench with MIX_ENV=test"

    config = Application.fetch_env!(@app, Endpoint)

    (config[:server] == true and config[:http] == [ip: @loopback, port: 0] and
       is_nil(config[:https])) || raise "select the ephemeral test listener with WOTEX_LAB_E2E=1"

    disabled = ~w(promex_enabled beamlens_enabled metrics_otlp metrics_durable
      metrics_durable_query metrics_scrape metrics_query metrics_hosted)a

    (Application.get_env(@app, :room_profiles, []) == [] and
       is_nil(Application.get_env(@app, :formal_engine)) and
       Enum.all?(disabled, &(Application.fetch_env!(@app, &1) == false))) ||
      raise "disable external Workbench profiles"

    config
  end

  defp check_host!(work, config) do
    executable = compile_client!(work)
    secret = Base.url_encode64(:crypto.strong_rand_bytes(64), padding: false)
    Application.put_env(@app, Endpoint, Keyword.put(config, :secret_key_base, secret))
    :ok = Logger.configure(level: :error)
    {:ok, started} = Application.ensure_all_started(@app)
    true = @app in started

    try do
      {:ok, {@loopback, port}} = Endpoint.server_info(:http)

      with_session(fn first ->
        with_session(fn other ->
          {:ok, %{room: isolated}} = Sessions.admit(other, :start_room)
          exercise!(work, executable, %{port: port, sessionToken: first, otherToken: other})
          {:ok, %{room: owner}} = Sessions.verify(first)
          3 = length(Room.runs(owner))
          [] = Room.runs(isolated)
        end)
      end)

      0 = Sessions.count()
      :ok
    after
      :ok = Application.stop(@app)
    end
  end

  defp with_session(run) do
    {:ok, session} = Sessions.open()

    try do
      {:ok, [%{id: "loopback"}]} = Sessions.room_profiles(session.token)
      run.(session.token)
    after
      :ok = Sessions.revoke(session.token)
    end
  end

  defp compile_client!(work) do
    File.cp!(Path.join(__DIR__, "support/control_client.mts"), Path.join(work, "control.mts"))
    modules = Path.join(@root, "hosts/workbench/node_modules")
    compiler = Path.join(modules, "typescript/bin/tsc6")
    types = Path.join(modules, "@types")

    env =
      Map.merge(Map.new(ChildEnvironment.cleared()), %{
        "HOME" => work,
        "TMPDIR" => work,
        "PATH" => System.fetch_env!("PATH")
      })

    {executable, 0} =
      System.cmd("node", ["-p", "process.execPath"], cd: work, env: env)

    node = String.trim(executable)
    args = [compiler, "--typeRoots", types | ~w(--strict --ignoreConfig --module NodeNext
      --target ES2022 --types node --lib ES2022,DOM control.mts)]
    {_, 0} = System.cmd(node, args, cd: work, env: env, stderr_to_stdout: true, into: IO.stream())
    node
  end

  defp exercise!(work, executable, inputs) do
    cleared = for {key, nil} <- ChildEnvironment.cleared(), do: {String.to_charlist(key), false}

    child =
      Port.open(
        {:spawn_executable, String.to_charlist(executable)},
        [
          :binary,
          :exit_status,
          :use_stdio,
          :stderr_to_stdout,
          {:cd, String.to_charlist(work)},
          {:args, [~c"control.mjs"]},
          {:env, cleared}
        ]
      )

    try do
      # Keep the two disposable tokens out of process arguments, files and logs.
      true = Port.command(child, [Jason.encode!(inputs), "\n"])

      receive do
        {^child, {:exit_status, 0}} -> :ok
        {^child, {:exit_status, code}} -> raise "control client failed at step #{code}"
        {^child, {:data, _}} -> raise "unexpected control client output"
      after
        45_000 -> raise "control client did not exit"
      end
    after
      if Port.info(child), do: Port.close(child)
    end
  end
end

case System.argv() do
  [archive] -> Wotex.Lab.Check.ControlClient.run!(archive)
  _ -> raise "expected an absolute path to the generated client tarball"
end
