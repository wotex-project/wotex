Code.require_file("support/pty_uart.ex", __DIR__)

# Verify both the loaded code and the on-disk files before and after the
# suite. The two applications must stay passive while the test owns the UART.
nil = System.get_env("WOTEX_PATH_DEPS")
root = File.cwd!()
build = Path.join([root, "_build", "test", "lib"])

digest = fn path ->
  bytes = File.read!(path)
  Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
end

modules = fn app, source ->
  false = Enum.any?(Application.started_applications(), &(elem(&1, 0) == app))
  true = Application.load(app) in [:ok, {:error, {:already_loaded, app}}]
  true = Application.spec(app, :mod) in [[], nil, :undefined]
  ebin = Path.join([build, Atom.to_string(app), "ebin"])
  [_ | _] = modules = Application.spec(app, :modules)

  for mod <- modules, into: %{} do
    {:module, ^mod} = Code.ensure_loaded(mod)
    beam = List.to_string(:code.which(mod))
    ^ebin = Path.dirname(beam)
    true = String.starts_with?(to_string(mod.module_info(:compile)[:source]), source <> "/")
    {mod, digest.(beam)}
  end
end

verify = fn ->
  zigbee = modules.(:wotex_zigbee, Path.expand("../wotex_zigbee/lib", root))
  uart = modules.(:circuits_uart, Path.join([root, "deps", "circuits_uart", "lib"]))
  priv = Path.join([build, "circuits_uart", "priv"])
  ^priv = List.to_string(:code.priv_dir(:circuits_uart))
  driver = Path.join(priv, "circuits_uart")
  true = File.regular?(driver)
  {zigbee, uart, digest.(driver)}
end

installation = verify.()
ExUnit.start(seed: 0, max_cases: 1)

ExUnit.after_suite(fn
  %{total: total, failures: 0, skipped: 0, excluded: 0} ->
    ^installation = verify.()
    {zigbee, uart, driver} = installation

    report = %{
      "tests" => total,
      "wotex_zigbee" => map_size(zigbee),
      "circuits_uart" => map_size(uart),
      "driver_sha256" => driver
    }

    File.write!("suite.json", :json.encode(report), [:exclusive])

  _ ->
    :ok
end)
