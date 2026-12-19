ExUnit.start(autorun: false, seed: 0, trace: true)

{_, []} =
  Code.with_diagnostics([log: true], fn ->
    for file <-
          ~w(decision_inputs decision_identity_consumer host_store host_inputs host_transaction host_consumer) do
      Code.require_file(file <> ".exs", __DIR__)
    end
  end)

%{total: 15, failures: 0, skipped: 0, excluded: 0} = ExUnit.run()
:no = :mnesia.system_info(:is_running)
