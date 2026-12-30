for source <- ~w(contract installation evidence runner) do
  Code.require_file("qualification/#{source}.exs", __DIR__)
end

alias Wotex.Zigbee.Check.Qualification.{Contract, Runner}

{status, report} = Runner.command(System.argv())
IO.binwrite(Contract.encode(report))
if status != 0, do: System.halt(status)
