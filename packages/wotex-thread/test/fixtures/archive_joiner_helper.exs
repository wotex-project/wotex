for name <- ~w(runtime_error_port software_network joiner_network software_cases) do
  Code.require_file("support/#{name}.ex", __DIR__)
end

# Check origins in this VM before handing a simulator to the consumer.
for app <- [:wotex, :wotex_runtime, :wotex_thread] do
  result = Application.load(app)
  true = result in [:ok, {:error, {:already_loaded, app}}]
  source = Path.expand("../packages/#{app}/lib") <> "/"
  ebin = Path.expand("_build/test/lib/#{app}/ebin") <> "/"
  [_ | _] = modules = Application.spec(app, :modules)

  for module <- modules do
    beam = Path.expand(to_string(:code.which(module)))
    file = Path.expand(to_string(module.module_info(:compile)[:source]))
    true = String.starts_with?(beam, ebin)
    true = String.starts_with?(file, source)
  end
end

ExUnit.start(formatters: [Wotex.Thread.SoftwareCases])
