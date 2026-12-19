ExUnit.start(autorun: false, trace: true, seed: 0)
{:ok, _} = Application.ensure_all_started(:telemetry)

for file <- ~w(model_custody model_workers identity_test model_test) do
  {_, diagnostics} =
    Code.with_diagnostics([log: true], fn ->
      Code.require_file("test/#{file}.exs", __DIR__)
    end)

  [] = diagnostics
end

closure = ArchiveModel.Custody.snapshot()
System.put_env("WOTEX_ROUTINES_MODEL_CLOSURE", closure)
%{total: 12, failures: 0, skipped: 0, excluded: 0} = ExUnit.run()
^closure = ArchiveModel.Custody.snapshot()
File.write!("model-completed", closure, [:exclusive])
