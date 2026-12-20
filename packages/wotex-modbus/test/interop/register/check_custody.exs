Code.require_file("deployment.exs", __DIR__)

defmodule Wotex.Modbus.Check.RegisterCustody do
  @moduledoc false

  alias Wotex.Modbus.Check.RegisterDeployment

  @stop ~s({"type":"stop","v":1}\n)

  @spec run([String.t()]) :: :ok
  def run(["--assembly-sha256", pin]) do
    Process.flag(:trap_exit, true)
    {:ok, deployment} = RegisterDeployment.verify(pin)
    {:error, :artifact_unverified} = RegisterDeployment.verify(String.duplicate("0", 64))

    :ok = access_checks!()

    for lang <- [:cpp, :rust] do
      for action <- [:stop, :close, :owner, :guardian, :child, :blocked, :too_large, :extra] do
        {:ok, ^deployment} = RegisterDeployment.verify(pin)
        {port, guardian, child} = open!(lang)

        try do
          check!(action, port, guardian, child)
          gone!([child, guardian], System.monotonic_time(:millisecond) + 1_000)
        after
          if Port.info(port), do: Port.close(port)
        end
      end

      IO.write("verified #{lang} custody, limits, framing and cleanup\n")
    end

    {:ok, ^deployment} = RegisterDeployment.verify(pin)
    :ok = access_checks!()
    {:ok, ^deployment} = RegisterDeployment.verify(pin)
    :ok
  end

  def run(_), do: raise("expected --assembly-sha256 with an independent assembly pin")

  # This process has the same UID as the custodian and decoder. Check
  # access outside their lifetimes so ETXTBSY cannot mask a writable file.
  defp access_checks! do
    root = "/opt/register"
    payload = Path.join(root, "payload")
    files = ~w(assembly.json closure.json) ++ Enum.map(File.ls!(payload), &Path.join("payload", &1))
    9 = length(files)
    :ok = create_probe!(System.tmp_dir!())

    for directory <- ["/", "/opt", root, payload] do
      denied!(create_probe!(directory))
    end

    for file <- files do
      denied!(writable_open(Path.join(root, file)))
    end

    IO.write("verified denied creation in four directories and denied writes to nine files\n")
    :ok
  end

  defp create_probe!(directory) do
    path = Path.join(directory, ".wotex-register-probe-#{System.pid()}")

    case File.write(path, "", [:exclusive]) do
      :ok ->
        try do
          {:ok, :open} = writable_open(path)
          :ok
        after
          File.rm!(path)
        end

      error ->
        error
    end
  end

  defp writable_open(path), do: File.open(path, [:append, :binary], fn _ -> :open end)

  defp denied!({:error, reason}) when reason in [:erofs, :eacces, :eperm], do: :ok
  defp denied!(_), do: raise("deployment access was not refused")

  defp open!(lang) do
    port = RegisterDeployment.open!(lang)
    {:os_pid, guardian} = Port.info(port, :os_pid)

    receive do
      {^port, {:data, <<"O", child::32>>}} ->
        true = guardian > 1 and child > 1 and guardian != child
        :ok = limits!(guardian, 16_777_216)
        :ok = limits!(child, 50_331_648)
        true = field(child, "PPid") == to_string(guardian)
        true = filters(child) == filters(guardian) + 1
        {port, guardian, child}

      {^port, _} ->
        raise "custody unavailable"
    after
      5_000 -> raise "custody deadline"
    end
  end

  defp limits!(pid, memory) do
    "1" = field(pid, "NoNewPrivs")
    "2" = field(pid, "Seccomp")
    "0000000000000000" = field(pid, "CapBnd")
    "0000000000000000" = field(pid, "CapEff")
    ["65532", "65532", "65532", "65532"] = String.split(field(pid, "Uid"))

    line =
      File.read!("/proc/#{pid}/limits")
      |> String.split("\n")
      |> Enum.find(&String.starts_with?(&1, "Max address space"))

    bytes = Integer.to_string(memory)
    ["Max", "address", "space", ^bytes, ^bytes, "bytes"] = String.split(line)
    :ok
  end

  defp filters(pid), do: String.to_integer(field(pid, "Seccomp_filters"))

  defp field(pid, key) do
    File.read!("/proc/#{pid}/status")
    |> String.split("\n")
    |> Enum.find(&String.starts_with?(&1, key <> ":"))
    |> String.split(":", parts: 2)
    |> List.last()
    |> String.trim()
  end

  defp check!(:stop, port, _, _) do
    true = Port.command(port, @stop)
    ended!(port, 0)
  end

  defp check!(:owner, port, _, _), do: Port.close(port)

  defp check!(:guardian, port, guardian, _) do
    signal!(guardian, "-KILL")
    ended!(port, 137)
  end

  defp check!(:child, port, _, child) do
    signal!(child, "-KILL")
    ended!(port, 65)
  end

  defp check!(:blocked, port, _, child) do
    signal!(child, "-STOP")
    true = Port.command(port, @stop)
    ended!(port, 65)
  end

  defp check!(action, port, _, _) do
    frame =
      case action do
        :close -> <<0>>
        :too_large -> :binary.copy(" ", 131_072) <> "\n"
        :extra -> @stop <> @stop
      end

    true = Port.command(port, frame)

    if action == :too_large do
      # The guard rejects the length prefix before the VM finishes the body.
      # EPIPE is not proof of reaping. Check both PIDs independently below.
      receive do
        {^port, {:exit_status, 65}} -> :ok
        {:EXIT, ^port, :epipe} -> :ok
        {^port, _} -> raise "unexpected oversized frame response"
      after
        1_000 -> raise "missed oversized frame deadline"
      end
    else
      ended!(port, 65)
    end
  end

  defp signal!(pid, signal) do
    {"", 0} =
      System.cmd("/usr/bin/kill", [signal, Integer.to_string(pid)],
        stderr_to_stdout: true,
        env: Enum.map(System.get_env(), fn {key, _} -> {key, nil} end)
      )
  end

  defp ended!(port, status) do
    receive do
      {^port, {:exit_status, ^status}} -> :ok
      {^port, _} -> raise "unexpected custody result"
    after
      1_000 -> raise "missed cleanup deadline"
    end
  end

  defp gone!(pids, until) do
    if Enum.any?(pids, &File.exists?("/proc/#{&1}")) do
      true = System.monotonic_time(:millisecond) < until
      Process.sleep(5)
      gone!(pids, until)
    end
  end
end

Wotex.Modbus.Check.RegisterCustody.run(System.argv())
