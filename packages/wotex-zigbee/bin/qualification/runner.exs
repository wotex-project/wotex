defmodule Wotex.Zigbee.Check.Qualification.Runner do
  @moduledoc false

  alias Wotex.Zigbee.Check.Qualification.Contract, as: C
  alias Wotex.Zigbee.Check.Qualification.{Evidence, Installation}

  @spec command([String.t()]) :: {0 | 1 | 2, map()}
  def command(arguments) do
    dispatch(arguments)
  rescue
    _ -> {2, %{"error" => "invalid input or installation"}}
  end

  defp dispatch(["plan", input, output]) do
    root = workspace!(input, output)
    inventory = C.decode(C.read!(input))
    data = C.encode(C.plan(inventory, Installation.verify!(root)))
    true = byte_size(data) <= 65_536
    C.write!(output, data)
    {0, %{"plan_sha256" => C.digest(data), "scope" => "software only"}}
  end

  defp dispatch([action, path, pin, directory]) when action in ["simulate", "verify"] do
    root = workspace!(path, directory)
    bytes = C.read!(path)
    ^pin = C.digest(bytes)
    plan = C.decode(bytes)
    ^plan = C.plan(plan["inventory"], Installation.verify!(root))
    ^bytes = C.encode(plan)
    context = %{plan: plan, pin: pin, root: root, directory: directory, path: path}

    if action == "simulate" do
      C.create!(directory)
      simulate(context)
    else
      verify(context)
    end
  end

  defp workspace!(a, b) do
    ^a = Path.expand(a)
    ^b = Path.expand(b)
    true = a != b
    root = Path.dirname(a)
    ^root = Path.dirname(b)
    C.private!(root)
    root
  end

  defp verify(context) do
    C.private!(context.directory)
    Evidence.verdict(context)
  rescue
    _ -> {1, %{"error" => "missing or invalid evidence", "scope" => "software only"}}
  end

  defp simulate(context) do
    deadline = now() + 900_000

    context.plan["cases"]
    |> Enum.with_index(1)
    |> Enum.reduce_while(:ok, fn {id, ordinal}, :ok ->
      unchanged!(context)
      true = now() < deadline
      case_started = now()
      {data, cleanup} = run(context, id, min(deadline, case_started + 60_000))
      record = Evidence.record(context, ordinal, now() - case_started, data, cleanup)
      if Evidence.retain!(context, record, data), do: {:cont, :ok}, else: {:halt, :failed}
    end)

    unchanged!(context)

    if Enum.all?(
         context.plan["cases"],
         &File.regular?(Path.join(context.directory, &1 <> ".json"))
       ) do
      Evidence.finish!(context)
    end

    verify(context)
  rescue
    _ -> {1, %{"error" => "simulation incomplete", "scope" => "software only"}}
  end

  defp unchanged!(context) do
    true = context.pin == C.digest(C.read!(context.path))
    manifest = Installation.verify!(context.root)
    true = context.plan === C.plan(context.plan["inventory"], manifest)
  end

  defp run(context, id, deadline) do
    scratch = Path.join(context.directory, ".case")
    C.create!(scratch)

    try do
      port = launch(context, id, scratch)

      try do
        collect(port, deadline, nil, 0)
      after
        if Port.info(port), do: Port.close(port)
      end
    after
      File.rm_rf!(scratch)
    end
  rescue
    _ -> {%{"failed" => true}, "unknown"}
  end

  defp launch(context, id, scratch) do
    root = Path.join(context.root, "installation")
    worker = Path.join(root, "test/support/qualification/worker.exs")

    args = [
      "--erl",
      "+S 2:2",
      "-pa",
      Path.join(root, "wotex_zigbee/ebin"),
      "-pa",
      Path.join(root, "circuits_uart/ebin"),
      worker,
      id,
      Base.encode64(C.encode(context.plan["inventory"]))
    ]

    env =
      for {key, _} <- System.get_env(),
          key not in ~w(PATH LANG LC_ALL HOME),
          do: {String.to_charlist(key), false}

    Port.open(
      {:spawn_executable, System.find_executable("elixir")},
      [
        :binary,
        :exit_status,
        :stderr_to_stdout,
        :use_stdio,
        {:line, 16_384},
        cd: scratch,
        env: [{~c"TMPDIR", String.to_charlist(scratch)} | env],
        args: args
      ]
    )
  end

  defp collect(port, deadline, result, bytes) when bytes <= 65_536 do
    left = deadline - now()
    true = left > 0

    receive do
      {^port, {:data, {:eol, "OBSERVATION " <> json}}} when is_nil(result) ->
        collect(port, deadline, C.decode(json), bytes + byte_size(json))

      {^port, {:data, {:eol, line}}} ->
        false = String.starts_with?(line, "OBSERVATION ")
        collect(port, deadline, result, bytes + byte_size(line) + 1)

      {^port, {:exit_status, 0}} when is_map(result) ->
        {result, "released"}

      {^port, _} ->
        raise "invalid worker output"
    after
      left -> raise "worker deadline exceeded"
    end
  end

  defp now, do: System.monotonic_time(:millisecond)
end
