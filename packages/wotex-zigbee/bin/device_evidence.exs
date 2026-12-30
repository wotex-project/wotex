Code.require_file("qualification/contract.exs", __DIR__)

for source <- ~w(plan samples record review cli) do
  Code.require_file("device/#{source}.exs", __DIR__)
end

{code, report} = Wotex.Zigbee.Check.Device.CLI.command(System.argv())
IO.binwrite(Wotex.Zigbee.Check.Qualification.Contract.encode(report))
System.halt(code)
