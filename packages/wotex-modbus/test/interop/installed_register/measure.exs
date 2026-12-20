defmodule Wotex.Modbus.Check.RegisterMeasure do
  @moduledoc false

  alias Wotex.Modbus.Check.{RegisterAdmission, RegisterDriver}
  alias Wotex.Modbus.{RegisterCodec, Value}
  alias Wotex.Modbus.RegisterCodec.Host
  alias Wotex.Runtime.{Codec, Context}
  alias Wotex.Runtime.Codec.Beam
  alias Wotex.Runtime.Implementation.Error

  @metadata %{"format" => "packed-bcd-v1"}
  @order %{"big" => :big, "little" => :little}
  @unsigned %{1 => :uint16, 2 => :uint32, 3 => :uint48, 4 => :uint64}

  @spec run!(map()) :: map()
  def run!(approval) do
    workload = File.read!("workload.json") |> JSON.decode!()

    configurations =
      for width <- workload["widths"],
          signed <- workload["signed"],
          scale <- workload["scales"],
          byte <- workload["orders"],
          word <- workload["orders"] do
        config = %{
          "registers" => width,
          "signed" => signed,
          "scale" => scale,
          "byte_order" => byte,
          "word_order" => word
        }

        vectors = cases(config)
        true = Enum.map(vectors, &elem(&1, 0)) == workload["cases"]
        {config, List.duplicate(vectors, workload["repeat"]) |> List.flatten()}
      end

    128 = length(configurations)

    for implementation <- [:scalar, :beam, :cpp, :rust], into: %{} do
      samples =
        for {{config, vectors}, generation} <- Enum.with_index(configurations, 1) do
          trial!(approval, implementation, config, vectors, generation)
        end

      {Atom.to_string(implementation), summary!(samples)}
    end
  end

  defp cases(%{"registers" => width, "signed" => signed, "scale" => scale} = config) do
    size = 4 * width - if(signed, do: 1, else: 0)
    digits = binary_part("1234567891234567", 0, size)
    sign = if signed, do: "C", else: ""
    prefix = binary_part(digits, 0, size - 1)
    tail = binary_part(digits, 1, size - 1)
    overflow = if scale == 32_767, do: :unsupported_value, else: decimal(prefix, scale + 1)
    valid = bytes(digits <> sign, config)

    {extra, expected} =
      if signed do
        {digits <> "D", decimal("-" <> digits, scale)}
      else
        {"0" <> tail, decimal(tail, scale)}
      end

    [
      {"digits", valid, @metadata, decimal(digits, scale)},
      {"zero", bytes(String.duplicate("0", size) <> sign, config), @metadata, decimal("0", 0)},
      {"trailing_zero", bytes(prefix <> "0" <> sign, config), @metadata, overflow},
      {"invalid_nibble", bytes("F" <> tail <> sign, config), @metadata, :invalid_input},
      {"wrong_width", valid <> <<0, 0>>, @metadata, :invalid_input},
      {"unsupported_format", valid, %{"format" => "other"}, :unsupported_format},
      {"negative_or_leading", bytes(extra, config), @metadata, expected}
    ]
  end

  defp decimal(coefficient, exponent),
    do: %{"type" => "decimal", "coefficient" => coefficient, "exponent" => exponent}

  defp bytes(packed, config) do
    words =
      for <<a, b <- Base.decode16!(packed)>>,
        do: if(config["byte_order"] == "little", do: <<b, a>>, else: <<a, b>>)

    if(config["word_order"] == "little", do: Enum.reverse(words), else: words)
    |> IO.iodata_to_binary()
  end

  defp trial!(approval, implementation, config, vectors, generation) do
    {startup, instance} = elapsed(fn -> start!(approval, implementation, config, generation) end)
    true = startup < 5_000_000_000

    {calls, native} =
      try do
        calls =
          for {{name, input, metadata, expected}, seq} <- Enum.with_index(vectors, 1) do
            {time, outcome} = elapsed(fn -> decode!(instance, input, metadata, seq, expected) end)
            true = time < 1_000_000_000
            {time, outcome, name}
          end

        {calls, Enum.sum(Enum.map(instance.pids, &peak!/1))}
      rescue
        error ->
          # A failed exchange can already have retired the Host. Preserve
          # the primary failure even if an explicit stop now fails too.
          cleanup_after_failure(instance)
          reraise error, __STACKTRACE__
      else
        result ->
          :ok = stop!(instance)
          result
      end

    %{calls: calls, startup: startup, native: native, vm: peak!("self")}
  end

  defp cleanup_after_failure(instance) do
    :ok = stop!(instance)
  catch
    _, _ -> IO.warn("register trial failed and explicit stop was unconfirmed")
  end

  defp start!(_, :scalar, config, _) do
    %{
      scalar: @unsigned[config["registers"]],
      pids: [],
      options: [byte_order: @order[config["byte_order"]], word_order: @order[config["word_order"]]]
    }
  end

  defp start!(approval, :beam, config, generation) do
    grant = RegisterAdmission.new!(approval, :beam, config, "beam", generation)
    {:ok, supervisor} = Task.Supervisor.start_link(max_children: 1)

    executor =
      {Beam,
       %{
         decoder: RegisterCodec,
         contract: RegisterCodec.contract(),
         task_supervisor: supervisor,
         current_inputs: grant.current,
         now: fn -> System.system_time(:millisecond) end
       }}

    %{plan: grant.plan, executor: executor, supervisor: supervisor, pids: []}
  end

  defp start!(approval, lang, config, generation) do
    grant = RegisterAdmission.new!(approval, lang, config, Atom.to_string(lang), generation)
    driver = RegisterDriver.start!(grant, self())
    pid = driver.profile.pid

    {:ok, host} =
      Host.start_link(%{
        owner: self(),
        plan: grant.plan,
        context: Context.new!(request_id: "start"),
        driver: {RegisterDriver, driver},
        current_inputs: grant.current,
        now: fn -> System.system_time(:millisecond) end
      })

    :ok = Host.await_ready(host)

    receive do
      {:native, ^pid, guard, child} ->
        %{plan: grant.plan, executor: {Host, host}, driver: pid, pids: [guard, child]}
    after
      0 -> raise "no custody observation"
    end
  end

  defp decode!(%{scalar: type, options: options}, input, _, _, _) do
    case Value.decode(for(<<word::16 <- input>>, do: word), type, options) do
      {:ok, scalar} when is_integer(scalar) -> :integer
      {:error, %Wotex.Modbus.Error{code: code}} -> code
    end
  end

  defp decode!(instance, input, metadata, seq, expected) do
    context = Context.new!(request_id: "meter/µ/#{seq}")
    key = instance.plan.instance_key

    case Codec.decode(instance.plan, input, metadata, context, instance.executor) do
      {:ok, %{instance_key: ^key, value: ^expected}} when is_map(expected) ->
        :decimal

      {:error, %Error{code: ^expected}} when is_atom(expected) ->
        expected

      {:error, %Error{code: code}} when is_atom(code) ->
        raise "register call #{seq} failed in generation #{key.generation} (#{code})"

      _ ->
        raise "register result mismatch"
    end
  end

  defp stop!(%{scalar: _}), do: :ok
  defp stop!(%{supervisor: supervisor}), do: Supervisor.stop(supervisor)

  defp stop!(%{executor: {Host, host}, driver: pid, pids: pids}) do
    monitor = Process.monitor(pid)
    :ok = Host.stop(host)

    receive do
      {:retired, ^pid, :confirmed_local} -> :ok
    after
      1000 -> raise "missing native cleanup"
    end

    receive do
      {:DOWN, ^monitor, :process, ^pid, :normal} -> :ok
    after
      1000 -> raise "driver survived stop"
    end

    false = Enum.any?(pids, &File.exists?("/proc/#{&1}"))
    :ok
  end

  defp elapsed(fun) do
    start = System.monotonic_time(:nanosecond)
    result = fun.()
    {System.monotonic_time(:nanosecond) - start, result}
  end

  defp peak!(pid) do
    [_, peak] = Regex.run(~r/^VmHWM:\s+([0-9]+) kB$/m, File.read!("/proc/#{pid}/status"))
    String.to_integer(peak) * 1024
  end

  defp summary!(samples) do
    calls = Enum.flat_map(samples, & &1.calls)
    1792 = length(calls)
    latencies = Enum.sort(Enum.map(calls, &elem(&1, 0)))
    durations = Enum.sort(Enum.map(samples, & &1.startup))

    %{
      "calls" => length(calls),
      "outcomes" => Enum.frequencies_by(calls, fn {_, outcome, _} -> Atom.to_string(outcome) end),
      "invalid_nibbles_accepted_as_integer" =>
        Enum.count(calls, &match?({_, :integer, "invalid_nibble"}, &1)),
      "startup_ns" => distribution(durations),
      "decode_ns" => distribution(latencies),
      "decode_calls_per_second" => div(1_000_000_000 * length(calls), max(1, Enum.sum(latencies))),
      "max_native_sum_hwm_bytes" => Enum.max(Enum.map(samples, & &1.native)),
      "shared_vm_hwm_bytes" => Enum.max(Enum.map(samples, & &1.vm))
    }
  end

  defp distribution(samples) do
    %{
      "p50" => Enum.at(samples, div(length(samples) - 1, 2)),
      "p95" => Enum.at(samples, div(95 * length(samples) + 99, 100) - 1),
      "max" => List.last(samples)
    }
  end
end
