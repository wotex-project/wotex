for source <- ~w(deployment approval admission driver measure) do
  Code.require_file(source <> ".exs", __DIR__)
end

ExUnit.start(autorun: false, seed: 0)

defmodule Wotex.Modbus.Check.InstalledRegisterTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Modbus.Check.{
    RegisterAdmission,
    RegisterApproval,
    RegisterDeployment,
    RegisterDriver,
    RegisterMeasure
  }

  alias Wotex.Modbus.RegisterCodec.Host
  alias Wotex.Runtime.{Codec, Context}
  alias Wotex.Runtime.Implementation.{Admission, Error, Lifecycle}

  @config %{
    "registers" => 1,
    "byte_order" => "big",
    "word_order" => "big",
    "signed" => false,
    "scale" => -2
  }
  @metadata %{"format" => "packed-bcd-v1"}

  setup_all do
    [receipt, core, runtime, modbus] = System.argv()
    archives = %{"wotex" => core, "wotex_runtime" => runtime, "wotex_modbus" => modbus}
    approval = RegisterApproval.read!(receipt, archives)
    %{"modules" => modules} = File.read!("installed-exchanges.json") |> JSON.decode!()
    installed!(modules)
    beam = digest(:erlang.term_to_binary(modules, [:deterministic]))
    {:ok, approval: Map.put(approval, :beam, beam), modules: modules, archives: archives}
  end

  test "a different receipt or archive selection fails before a launch", ctx do
    assert_raise RuntimeError, fn ->
      RegisterApproval.read!(String.duplicate("a", 64), ctx.archives)
    end

    changed = Map.put(ctx.archives, "wotex", ctx.archives["wotex_runtime"])
    assert_raise RuntimeError, fn -> RegisterApproval.read!(ctx.approval.approved, changed) end
    swapped = put_in(ctx.approval.descriptors["cpp"], ctx.approval.descriptors["rust"])
    assert_raise MatchError, fn -> grant(swapped.approval, :cpp, 1) end
    refute_received {:native, _, _, _}
  end

  test "revoked at admission or at handoff cannot open", ctx do
    for where <- [:host, :handoff] do
      original = grant(ctx.approval, :cpp, 1)
      revoked = grant(ctx.approval, :cpp, 1)
      :atomics.put(revoked.permission, 1, 1)

      assert {:error, %Error{code: :security_denied}} =
               Admission.revalidate(revoked.plan.admission, revoked.current.())

      selected = if where == :host, do: revoked, else: original
      driver = RegisterDriver.start!(%{selected | current: revoked.current}, self())
      pid = driver.profile.pid
      {:ok, host} = Host.start_link(options(selected, self(), driver))
      down!(host)

      if where == :host do
        assert [] == :ets.lookup(driver.table, :claim)
        send(pid, :discard)
      else
        assert_receive {:retired, ^pid, :confirmed_local}, 1_000
      end

      down!(pid)
      refute_received {:native, ^pid, _, _}
    end
  end

  test "a Host lost between reservation and native handoff never opens", ctx do
    selected = grant(ctx.approval, :rust, 1)
    driver = RegisterDriver.start!(selected, self())
    pid = driver.profile.pid
    true = :erlang.suspend_process(pid)

    try do
      {:ok, host} = Host.start_link(options(selected, self(), driver))
      Process.unlink(host)
      await!(fn -> :ets.member(driver.table, :claim) end)
      Process.exit(host, :kill)
      down!(host)
    after
      true = :erlang.resume_process(pid)
    end

    down!(pid)
    refute_received {:native, ^pid, _, _}
  end

  test "a suspended driver admits no second request or revoked reply", ctx do
    instance = open!(ctx.approval, :cpp, 1)
    true = :erlang.suspend_process(instance.driver)
    task = Task.async(fn -> decode(instance) end)

    try do
      await!(fn -> :ets.member(instance.config.table, :request) end)
      assert {:error, %Error{code: :overloaded}} = decode(instance)
      :atomics.put(instance.grant.permission, 1, 1)
    after
      true = :erlang.resume_process(instance.driver)
    end

    assert {:error, %Error{code: :security_denied}} = Task.await(task)
    retired!(instance)
  end

  test "consumer explicitly replaces after retirement, without recompilation", ctx do
    first = open!(ctx.approval, :cpp, 1)
    assert_decimal!(first)
    assert :ok = Host.stop(first.host)
    retired!(first)
    installed!(ctx.modules)
    second = open!(ctx.approval, :rust, 2)
    assert {:error, %Error{code: :stale_generation}} = decode(%{second | grant: first.grant})
    assert_decimal!(second)
    assert :ok = Host.stop(second.host)
    retired!(second)
    installed!(ctx.modules)
  end

  test "a refused cutover preserves the current route until a fresh candidate is ready", ctx do
    old = open!(ctx.approval, :cpp, 1)
    denied = open!(ctx.approval, :rust, 2)
    :atomics.put(denied.grant.permission, 1, 1)
    assert {:error, %Error{code: :security_denied}} = replace(old, denied)
    assert_decimal!(old)
    assert :ok = Host.stop(denied.host)
    retired!(denied)

    fresh = open!(ctx.approval, :rust, 3)
    assert {:ok, draining, ready} = replace(old, fresh)
    assert ready == fresh.lifecycle
    assert draining.state == :draining
    assert :ok = Host.stop(old.host)
    retired!(old)
    assert step(draining, :cleanup_confirmed, :confirmed_local).state == :stopped
    assert {:error, %Error{code: :stale_generation}} = decode(%{fresh | grant: old.grant})
    assert_decimal!(fresh)
    assert :ok = Host.stop(fresh.host)
    retired!(fresh)
  end

  test "concurrent owners cannot claim or close another channel", ctx do
    first = open!(ctx.approval, :rust, 1)
    other = open!(ctx.approval, :cpp, 1, self(), "other")
    refute first.child == other.child
    assert {:error, :codec_unavailable} = RegisterDriver.close(make_ref(), 1000, first.config)

    assert {:error, :enforcement_unavailable} =
             RegisterDriver.open(
               self(),
               self(),
               make_ref(),
               first.grant.plan,
               first.config.limits,
               first.config
             )

    assert_decimal!(first)
    assert_decimal!(other)
    assert :ok = Host.stop(first.host)
    retired!(first)
    assert_decimal!(other)
    assert :ok = Host.stop(other.host)
    retired!(other)
  end

  test "host, driver and owner loss independently release native resources", ctx do
    for language <- [:cpp, :rust], kind <- [:driver, :host, :owner] do
      owner =
        spawn(fn ->
          receive do
            :done -> :ok
          end
        end)

      try do
        active = open!(ctx.approval, language, 1, owner)
        assert_decimal!(active)
        Process.exit(Map.fetch!(active, kind), :kill)
        down!(active.host)
        down!(active.driver)
        gone!(active)
      after
        send(owner, :done)
      end
    end
  end

  test "a lost caller retires the generation without replay", ctx do
    instance = open!(ctx.approval, :rust, 1)
    true = :erlang.suspend_process(instance.driver)
    caller = spawn(fn -> decode(instance) end)

    try do
      await!(fn -> :ets.member(instance.config.table, :request) end)
      Process.exit(caller, :kill)
      await!(fn -> :ets.member(instance.config.table, :close) end)
    after
      true = :erlang.resume_process(instance.driver)
    end

    retired!(instance)
    assert {:error, %Error{}} = decode(instance)
  end

  test "deadline expiry never returns a value from a frozen decoder", ctx do
    instance = open!(ctx.approval, :cpp, 1)
    env = Enum.map(System.get_env(), fn {key, _} -> {key, nil} end)
    {"", 0} = System.cmd("/usr/bin/kill", ["-STOP", Integer.to_string(instance.child)], env: env)
    deadline = System.system_time(:millisecond) + 100
    context = Context.new!(request_id: "short", deadline: deadline)
    assert {:error, %Error{code: :deadline_exceeded}} = decode(instance, context)
    retired!(instance)
  end

  @tag timeout: 120_000
  test "same workload, scalar control and three exact projections", ctx do
    installed!(ctx.modules)
    summary = RegisterMeasure.run!(ctx.approval)

    expected = %{
      "decimal" => 960,
      "invalid_input" => 512,
      "unsupported_value" => 64,
      "unsupported_format" => 256
    }

    for key <- ~w(beam cpp rust), do: assert(summary[key]["outcomes"] == expected)
    assert summary["scalar"]["invalid_nibbles_accepted_as_integer"] == 192
    assert summary["scalar"]["outcomes"]["unsupported_type"] == 448
    assert {:ok, deployment} = RegisterDeployment.verify(ctx.approval.deployment.pin)
    assert deployment == ctx.approval.deployment
    installed!(ctx.modules)

    record = %{
      "schema" => "wotex.register-check-result@1",
      "assembly" => deployment.assembly,
      "archives" => ctx.archives,
      "approved" => ctx.approval.approved,
      "modules_sha256" => ctx.approval.beam,
      "descriptors" => ctx.approval.descriptors,
      "deployment_sha256" => deployment.evidence,
      "workload_sha256" => digest(File.read!("workload.json")),
      "lock_sha256" => digest(File.read!("mix.lock")),
      "measurements" => summary
    }

    File.write!("register-check.json", JSON.encode!(record), [:binary, :exclusive])
  end

  defp grant(approval, language, generation, id \\ "meter"),
    do: RegisterAdmission.new!(approval, language, @config, id, generation)

  defp options(grant, owner, driver) do
    %{
      owner: owner,
      plan: grant.plan,
      driver: {RegisterDriver, driver},
      current_inputs: grant.current,
      now: fn -> System.system_time(:millisecond) end,
      context: Context.new!(request_id: "startup")
    }
  end

  defp open!(approval, language, generation, owner \\ self(), id \\ "meter") do
    grant = grant(approval, language, generation, id)
    {:ok, admitted} = Lifecycle.new(grant.plan)
    starting = step(admitted, :start, nil)
    driver = RegisterDriver.start!(grant, owner)
    pid = driver.profile.pid
    assert {:ok, host} = Host.start_link(options(grant, owner, driver))
    Process.unlink(host)
    assert :ok = Host.await_ready(host)
    assert_receive {:native, ^pid, guard, child}, 1000
    lifecycle = step(starting, :ready, nil)

    %{
      host: host,
      owner: owner,
      driver: pid,
      config: driver,
      grant: grant,
      guard: guard,
      lifecycle: lifecycle,
      child: child
    }
  end

  defp decode(instance, context \\ Context.new!(request_id: "meter")) do
    Codec.decode(instance.grant.plan, <<0x12, 0x34>>, @metadata, context, {Host, instance.host})
  end

  defp step(state, type, outcome) do
    {:ok, next} =
      Lifecycle.transition(state, %{
        type: type,
        instance_key: state.instance_key,
        reason: nil,
        cleanup_outcome: outcome
      })

    next
  end

  defp replace(previous, candidate) do
    Lifecycle.replace(
      {previous.lifecycle, previous.grant.plan},
      {candidate.lifecycle, candidate.grant.plan},
      candidate.grant.current.()
    )
  end

  defp assert_decimal!(instance) do
    assert {:ok, result} = decode(instance)
    assert result.instance_key == instance.grant.plan.instance_key
    assert result.value == %{"type" => "decimal", "coefficient" => "1234", "exponent" => -2}
  end

  defp retired!(%{driver: driver} = instance) do
    assert_receive {:retired, ^driver, :confirmed_local}, 1_500
    down!(instance.host)
    down!(driver)
    gone!(instance)
  end

  defp down!(pid) do
    ref = Process.monitor(pid)
    assert_receive {:DOWN, ^ref, :process, ^pid, _}, 1500
  end

  defp gone!(instance) do
    await!(fn ->
      not File.exists?("/proc/#{instance.guard}") and
        not File.exists?("/proc/#{instance.child}")
    end)
  end

  defp await!(fun), do: wait!(fun, System.monotonic_time(:millisecond) + 750)

  defp wait!(fun, until) do
    unless fun.() do
      assert System.monotonic_time(:millisecond) < until
      Process.sleep(1)
      wait!(fun, until)
    end
  end

  defp installed!(modules) do
    running = Enum.map(Application.started_applications(), &elem(&1, 0))
    dir = System.fetch_env!("WOTEX_ARCHIVE_CONSUMER_ROOT")

    for app <- [:wotex, :wotex_runtime, :wotex_modbus] do
      refute app in running
      assert Application.load(app) in [:ok, {:error, {:already_loaded, app}}]
      name = Atom.to_string(app)
      ebin = Path.join([dir, "_build/lib", name, "ebin"])
      expected = Map.fetch!(modules, name)
      paths = Application.spec(app, :modules)
      assert length(paths) == map_size(expected)

      for module <- paths do
        assert {:module, ^module} = Code.ensure_loaded(module)
        path = List.to_string(:code.which(module))
        assert Path.dirname(path) == ebin
        assert expected[Atom.to_string(module)] == digest(File.read!(path))
      end
    end
  end

  defp digest(data), do: :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)
end

%{total: 11, failures: 0, skipped: 0, excluded: 0} = ExUnit.run()
