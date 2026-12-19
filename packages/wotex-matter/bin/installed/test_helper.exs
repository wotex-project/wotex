apps = [:wotex, :wotex_runtime, :wotex_matter]
root = Path.expand("..", File.cwd!())

passive = fn ->
  running = Enum.map(Application.started_applications(), &elem(&1, 0))

  for app <- apps do
    false = app in running
    true = Application.spec(app, :mod) in [nil, [], :undefined]
  end
end

nil = System.get_env("WOTEX_PATH_DEPS")

for app <- apps do
  true = Application.load(app) in [:ok, {:error, {:already_loaded, app}}]
  name = Atom.to_string(app)
  ebin = Path.join([File.cwd!(), "_build", "test", "lib", name, "ebin"])
  source = Path.join([root, name, "lib"]) <> "/"
  [_ | _] = modules = Application.spec(app, :modules)

  for module <- modules do
    {:module, ^module} = Code.ensure_loaded(module)
    ^ebin = module |> :code.which() |> List.to_string() |> Path.dirname()
    true = String.starts_with?(to_string(module.module_info(:compile)[:source]), source)
  end

  IO.puts("#{name} installed #{length(modules)} modules")
end

{:ok, _} = Application.ensure_all_started(:crypto)
{:ok, _} = Application.ensure_all_started(:telemetry)
passive.()
ExUnit.start()

ExUnit.after_suite(fn
  %{total: total, failures: 0, skipped: 0, excluded: 0} ->
    passive.()
    File.write!("suite-count", Integer.to_string(total), [:exclusive])

  _ ->
    :ok
end)
