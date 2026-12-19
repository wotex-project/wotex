[family] = System.argv()

expected =
  case family do
    "source-trace" -> 20
    "private-journal" -> 11
  end

ExUnit.start(autorun: false, trace: true, seed: 0)

passive = fn ->
  started = Enum.map(Application.started_applications(), &elem(&1, 0))
  [] = Enum.filter([:wotex, :wotex_continuum, :wotex_routines], &(&1 in started))
end

passive.()

{_, []} =
  Code.with_diagnostics([log: true], fn ->
    if family == "source-trace" do
      Code.require_file("support/source_truth_oracle.exs", __DIR__)
      Code.require_file("support/source_transition_oracle.exs", __DIR__)
    end

    for test <- Path.wildcard("test/*_test.exs"), do: Code.require_file(test, __DIR__)
  end)

%{total: ^expected, failures: 0, skipped: 0, excluded: 0} = ExUnit.run()
passive.()
