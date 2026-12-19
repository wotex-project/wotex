{_, []} =
  Code.with_diagnostics([log: true], fn ->
    for file <- ~w(decision_inputs host_store host_inputs host_transaction host_recovery) do
      Code.require_file(file <> ".exs", __DIR__)
    end
  end)

:ok = ArchiveHost.Recovery.run(System.argv())
