defmodule Wotex.Lab.Check.GuestConsole do
  @moduledoc false

  alias Wotex.Lab.Check.ChildEnvironment

  @limit 524_288
  @exit <<1, ?x>>

  @spec command!(Path.t(), String.t(), [String.t()], pos_integer()) :: binary()
  def command!(dir, tool, args, timeout \\ 60_000) when timeout in 1..60_000 do
    run!(dir, tool, args, fn port -> output!(port, :exit, deadline(timeout), "") end)
  end

  @doc "Streams bounded tool output into a fresh regular file in the private workspace."
  @spec capture!(Path.t(), String.t(), [String.t()], String.t(), pos_integer()) :: :ok
  def capture!(dir, tool, args, name, limit) when limit in 1..134_217_728 do
    name == Path.basename(name) || raise "expected a file name"

    File.open!(Path.join(dir, name), [:write, :exclusive, :raw, :binary], fn file ->
      run!(dir, tool, args, &copy!(&1, file, deadline(60_000), limit))
    end)
  end

  @spec observe!(Path.t(), [String.t()], [String.t()]) :: [binary()]
  def observe!(dir, args, commands) do
    run!(dir, "qemu-system-aarch64", args, fn port ->
      prompt!(port, 1, 120_000)

      for {command, index} <- Enum.with_index(commands, 2) do
        true = Port.command(port, [command, ?\r])
        prompt!(port, index, 30_000)
      end
    end)
  end

  defp prompt!(port, index, timeout) do
    output!(port, "iex(#{index})> ", deadline(timeout), "")
  end

  defp run!(dir, tool, args, action) do
    executable = System.find_executable(tool) || raise "missing #{tool}"

    env =
      Enum.map(ChildEnvironment.cleared(), fn {key, nil} -> {String.to_charlist(key), false} end)

    port =
      Port.open({:spawn_executable, executable}, [
        :binary,
        :exit_status,
        :use_stdio,
        :stderr_to_stdout,
        args: args,
        cd: dir,
        env: env
      ])

    try do
      result = action.(port)
      if tool == "qemu-system-aarch64", do: stop!(port)
      result
    after
      if Port.info(port), do: terminate!(port)
      discard_output(port)
    end
  end

  defp copy!(port, file, deadline, limit) do
    case next!(port, deadline) do
      :exit ->
        :ok

      chunk when byte_size(chunk) <= limit ->
        :ok = :file.write(file, chunk)
        copy!(port, file, deadline, limit - byte_size(chunk))

      _ ->
        raise "guest file output limit exceeded"
    end
  end

  defp output!(port, until, deadline, data) do
    case next!(port, deadline) do
      :exit when until == :exit ->
        data

      :exit ->
        raise "guest command exited before the prompt"

      chunk when byte_size(data) + byte_size(chunk) <= @limit ->
        buffer = data <> chunk

        if until != :exit and matched?(buffer, until, byte_size(data)) do
          buffer
        else
          output!(port, until, deadline, buffer)
        end

      _ ->
        raise "guest console output limit exceeded"
    end
  end

  defp next!(port, deadline) do
    remaining = deadline - System.monotonic_time(:millisecond)
    if remaining <= 0, do: raise("guest command timed out")

    receive do
      {^port, {:data, chunk}} -> chunk
      {^port, {:exit_status, 0}} -> :exit
      {^port, {:exit_status, status}} -> raise "guest command exited unexpectedly (#{status})"
    after
      remaining -> raise "guest command timed out"
    end
  end

  defp matched?(buffer, prompt, offset) do
    start = max(0, offset - byte_size(prompt) + 1)
    :binary.match(buffer, prompt, scope: {start, byte_size(buffer) - start}) != :nomatch
  end

  defp stop!(port) do
    true = Port.command(port, @exit)

    receive do
      {^port, {:exit_status, 0}} -> :ok
      {^port, {:exit_status, status}} -> raise "guest shutdown failed (#{status})"
    after
      5_000 ->
        raise "guest did not acknowledge shutdown"
    end
  end

  defp terminate!(port) do
    case Port.info(port, :os_pid) do
      {:os_pid, pid} ->
        # A short-lived writer can exit just as we hit a size limit.
        # The exit status below confirms termination in either case.
        System.cmd("kill", ["-KILL", Integer.to_string(pid)],
          env: ChildEnvironment.cleared(),
          stderr_to_stdout: true
        )

      nil ->
        :ok
    end

    receive do
      {^port, {:exit_status, _}} -> :ok
    after
      5_000 -> raise "could not confirm guest command termination"
    end
  end

  defp discard_output(port) do
    receive do
      {^port, {:data, _}} -> discard_output(port)
      {^port, {:exit_status, _}} -> :ok
    after
      0 -> :ok
    end
  end

  defp deadline(ms), do: System.monotonic_time(:millisecond) + ms
end
