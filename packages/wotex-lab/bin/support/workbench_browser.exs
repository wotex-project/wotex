defmodule Wotex.Lab.Check.WorkbenchBrowser do
  @moduledoc false

  alias Wotex.Lab.Check.{ChildEnvironment, RendererSources}

  @client_timeout 180_000
  @server_timeout 30_000
  @client_keys ~w(HOME PATH LANG LC_ALL MIX_HOME HEX_HOME PLAYWRIGHT_BROWSERS_PATH RUSTLER_PRECOMPILED_GLOBAL_CACHE_PATH)
  @documentation ~w(viewport_320 viewport_1280 search)
  @journeys ~w(mounted fallback)

  # The release stays in its own extraction. Only the test client needs
  # access to the source project, Mix and the installed Chromium browser.
  @spec run!(
          Path.t(),
          Path.t(),
          list(),
          String.t(),
          {Path.t(), keyword(), :fixture | {Path.t(), String.t()}}
        ) :: {String.t(), 0}
  def run!(root, release, environment, smoke, {host, sources, selection}) do
    script =
      smoke <>
        ~S'''

        true = Enum.all?(checks, fn {_, passed} -> passed end)
        {:ok, _} = Task.start(fn -> Process.sleep(450_000); System.halt(1) end)
        IO.puts("WORKBENCH_ARCHIVE_PORT #{port}")

        case IO.gets("") do
          "documentation\n" ->
            0 = WotexLabWorkbench.Sessions.count()
            IO.puts("WORKBENCH_DOCUMENTATION_INERT")
            "stop\n" = IO.gets("")

          "stop\n" ->
            :ok
        end
        '''

    port =
      Port.open({:spawn_executable, release}, [
        :binary,
        :exit_status,
        :use_stdio,
        :stderr_to_stdout,
        line: 8_192,
        cd: root,
        env: Enum.map(environment, &port_variable/1),
        args: ["eval", script]
      ])

    try do
      {number, checks} = ready(port, nil, deadline())

      try do
        [manifest] =
          Path.wildcard(
            Path.join(root, "lib/wotex_lab_workbench-*/priv/static/.vite/manifest.json"),
            match_dot: true
          )

        env = client_env(sources, number, manifest)
        documentation = publication!(host, env, port, selection)
        client!(host, env, "archive_journeys_test.exs", "workbench_archive", @journeys)
        IO.puts("workbench archive: mounted and fallback browser journeys passed")
        {checks <> documentation <> ",browser_mounted=true,browser_fallback=true", 0}
      after
        if Port.info(port) do
          true = Port.command(port, "stop\n")
          :ok = stopped(port, deadline())
        else
          raise "Workbench archive exited before shutdown"
        end
      end
    after
      if Port.info(port), do: Port.close(port)
    end
  end

  defp port_variable({key, nil}), do: {String.to_charlist(key), false}
  defp port_variable({key, value}), do: {String.to_charlist(key), String.to_charlist(value)}

  defp deadline, do: System.monotonic_time(:millisecond) + @server_timeout

  defp remaining(deadline) do
    left = deadline - System.monotonic_time(:millisecond)
    if left <= 0, do: raise("Workbench archive process exceeded its deadline")
    left
  end

  defp ready(port, checks, deadline) do
    receive do
      {^port, {:data, {:eol, "WORKBENCH_ARCHIVE_CHECKS " <> _ = line}}} ->
        ready(port, line, deadline)

      {^port, {:data, {:eol, "WORKBENCH_ARCHIVE_PORT " <> number}}} when is_binary(checks) ->
        {value, ""} = Integer.parse(number)
        true = value in 1..65_535
        {value, checks}

      {^port, {:data, _}} ->
        ready(port, checks, deadline)

      {^port, {:exit_status, status}} ->
        raise "Workbench archive exited before its browser check (#{status})"
    after
      remaining(deadline) -> raise "Workbench archive did not start"
    end
  end

  defp stopped(port, deadline) do
    receive do
      {^port, {:data, _}} -> stopped(port, deadline)
      {^port, {:exit_status, 0}} -> :ok
      {^port, {:exit_status, status}} -> raise "Workbench archive exited with #{status}"
    after
      remaining(deadline) -> raise "Workbench archive did not stop"
    end
  end

  defp client_env(sources, number, manifest) do
    ChildEnvironment.cleared()
    |> Map.new()
    |> Map.merge(Map.take(System.get_env(), @client_keys))
    |> Map.merge(Map.new(RendererSources.environment(sources)))
    |> Map.merge(%{
      "MIX_ENV" => "test",
      "WOTEX_PATH_DEPS" => "1",
      "WOTEX_LAB_E2E" => "1",
      "WOTEX_LAB_ARCHIVE_MANIFEST" => manifest,
      "WOTEX_LAB_ARCHIVE_PORT" => Integer.to_string(number)
    })
  end

  defp publication!(_, _, _, :fixture), do: ""

  defp publication!(host, env, port, {root, digest}) do
    env =
      Map.merge(env, %{
        "WOTEX_LAB_DOCUMENTATION" => "1",
        "WOTEX_LAB_DOCUMENTATION_ARTIFACT" => root
      })

    client!(
      host,
      env,
      "documentation_publication_test.exs",
      "documentation_publication",
      @documentation
    )

    ^digest = Wotex.Lab.Evidence.Digest.file!(Path.join(root, ".wotex/hosted-site.json"))
    true = Port.command(port, "documentation\n")
    await_inert(port, deadline())
    IO.puts("workbench archive: release and static readers agree without a session")
    ",browser_readers=true,browser_search=true,browser_documentation_inert=true"
  end

  defp await_inert(port, deadline) do
    receive do
      {^port, {:data, {:eol, "WORKBENCH_DOCUMENTATION_INERT"}}} ->
        :ok

      {^port, {:data, _}} ->
        await_inert(port, deadline)

      {^port, {:exit_status, status}} ->
        raise "Workbench failed its documentation check (#{status})"
    after
      remaining(deadline) -> raise "Workbench did not confirm the session count"
    end
  end

  defp client!(host, env, file, tag, journeys) do
    args = ["test", "test/e2e/" <> file, "--include", tag, "--seed", "0", "--warnings-as-errors"]

    task =
      Task.async(fn ->
        System.cmd("mix", args, cd: host, env: Map.to_list(env), stderr_to_stdout: true)
      end)

    case Task.yield(task, @client_timeout) || Task.shutdown(task, :brutal_kill) do
      {:ok, {output, 0}} ->
        for name <- journeys do
          String.contains?(output, "WORKBENCH_JOURNEY #{name}") ||
            raise "Workbench archive did not exercise the #{name} journey"
        end

      {:ok, {output, status}} ->
        raise "Workbench browser check failed (#{status}):\n#{String.slice(output, -8_192..-1//1)}"

      nil ->
        raise "Workbench browser check timed out"
    end
  end
end
