# Run the two fixed corpora independently in the fresh consumer. No path
# outside its build may supply a producer or WoTEx library module.
ExUnit.start(autorun: false, trace: true, seed: 0)

apps = [:wotex, :wotex_continuum, :wotex_routines, :ex_booking, :tz]

check = fn ->
  running = Enum.map(Application.started_applications(), &elem(&1, 0))

  for app <- apps do
    true = Application.load(app) in [:ok, {:error, {:already_loaded, app}}]
    false = app in running
    ebin = Path.join([File.cwd!(), "_build", "test", "lib", Atom.to_string(app), "ebin"])
    modules = Application.spec(app, :modules)
    true = is_list(modules) and modules != []

    for module <- modules do
      expected = Path.join(ebin, Atom.to_string(module) <> ".beam")
      ^expected = List.to_string(:code.which(module))
    end

    Mix.shell().info("#{app} #{Application.spec(app, :vsn)} verified modules: #{length(modules)}")
  end
end

check.()

families =
  case System.argv() do
    ["calendar"] -> [{"calendar", 10}]
    ["civil"] -> [{"calendar", 10}, {"civil", 11}]
  end

for {name, expected} <- families do
  {_, []} =
    Code.with_diagnostics([log: true], fn ->
      Code.require_file("test/#{name}_consumer_test.exs", __DIR__)
    end)

  %{total: ^expected, failures: 0, skipped: 0, excluded: 0} = ExUnit.run()
  Mix.shell().info("#{name} consumer passed #{expected} cases")
end

check.()
File.write!("occurrence-completed", JSON.encode!(Map.new(families)), [:exclusive])
