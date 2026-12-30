defmodule Wotex.Zigbee.Check.Qualification.Worker do
  @moduledoc false

  @fields ~w(duration_ms max_gap_ms minimum_reports poll_ms batch timeout_ms remote_endpoint
             profile_id cluster attribute_id type manufacturer)a

  @spec run([String.t()]) :: :ok
  def run([id, encoded]) do
    root = Path.expand("../../..", __DIR__)

    for app <- [:wotex_zigbee, :circuits_uart] do
      :ok = Application.load(app)
      true = Application.spec(app, :mod) in [[], nil, :undefined]

      for mod <- Application.spec(app, :modules) do
        {:module, ^mod} = Code.ensure_loaded(mod)
        expected = Path.join([root, Atom.to_string(app), "ebin", "#{mod}.beam"])
        ^expected = List.to_string(:code.which(mod))
      end
    end

    ExUnit.start(autorun: false, max_cases: 1, seed: 0, timeout: 45_000, formatters: [])
    result = execute(root, id, encoded)
    IO.binwrite(["OBSERVATION ", :json.encode(result), "\n"])
  end

  defp execute(root, "offline", _) do
    Code.require_file("test/wotex/zigbee/disk_continuity_test.exs", root)
    run_tests()
  end

  defp execute(root, id, encoded) do
    Code.require_file("test/support/pty_uart.ex", root)
    Code.require_file("test/wotex/zigbee/serial_pty_test.exs", root)

    if id in ["mains", "sleepy"] do
      bytes = Base.decode64!(encoded)
      {data, :ok, ""} = :json.decode(bytes, :ok, %{null: nil})

      %{
        "sample" => %{"role" => ^id} = sample,
        "inventory_sha256" => inventory,
        "version" => version,
        "plan_sha256" => _
      } = data

      true = map_size(data) == 4 and version in [1, 2]
      plan = Map.new(@fields, &{&1, Map.fetch!(sample, Atom.to_string(&1))})
      role = if id == "mains", do: :mains, else: :sleepy

      plan =
        Map.merge(plan, %{role: role, inventory_sha256: Base.decode16!(inventory, case: :lower)})

      {offsets, counters} = Map.pop!(measure(plan, version), :offsets)
      counters = Map.update!(counters, :cohort_sha256, &Base.encode16(&1, case: :lower))
      observation(version, bytes, offsets, counters)
    else
      ExUnit.configure(exclude: [:test], include: [qualification: id])
      run_tests()
    end
  end

  # This module is compiled from the installed fixture only after the code path checks.
  @compile {:no_warn_undefined, Wotex.Zigbee.SerialPtyTest}
  defp measure(plan, version), do: Wotex.Zigbee.SerialPtyTest.qualification_sample(plan, version)

  defp observation(1, _, offsets, counters), do: %{events: offsets, counters: counters}

  defp observation(2, bytes, offsets, sample) do
    {selector, counters} = Map.pop!(sample, :selector_sha256)

    %{
      events: offsets,
      counters: counters,
      selector_sha256: selector,
      input_sha256: Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
    }
  end

  defp run_tests do
    %{total: total, failures: 0, excluded: excluded, skipped: 0} = ExUnit.run()
    %{checks: total - excluded}
  end
end

# Orphaned workers must exit independently of the supervising command.
spawn(fn ->
  Process.sleep(60_000)
  System.halt(1)
end)

Wotex.Zigbee.Check.Qualification.Worker.run(System.argv())
