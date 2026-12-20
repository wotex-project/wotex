Code.require_file("../test/support/installed_runtime.exs", __DIR__)
Code.require_file("../test/support/implementation_factory.ex", __DIR__)

alias Wotex.Runtime.Codec.{Call, JSON, Value, Wire}
alias Wotex.Runtime.Context
alias Wotex.Runtime.Implementation.{Admission, Error, Lifecycle, Plan, Policy}
alias Wotex.Runtime.TestSupport.ImplementationFactory, as: F

# The benchmark has no installed release. Pin a synthetic deployment explicitly.
host =
  InstalledRuntime.install(%{"kind" => "beam_release", "identity" => String.duplicate("b", 64)})

plan = InstalledRuntime.plan(host, 1)
admission = plan.admission

validator = fn config, schema ->
  if config == %{} and schema == host.descriptor.value["configuration_schema"],
    do: :ok,
    else: {:error, :schema_mismatch}
end

{:ok, denied} = Policy.new(Map.put(host.inputs.policy.value, "security_status", "denied"))
revoked = %{host.inputs | policy: denied}
{:ok, lifecycle} = Lifecycle.new(plan)
start = %{instance_key: plan.instance_key, type: :start, reason: nil, cleanup_outcome: nil}

ready = fn candidate ->
  event = %{start | instance_key: candidate.instance_key}
  {:ok, initial} = Lifecycle.new(candidate)
  {:ok, starting} = Lifecycle.transition(initial, event)
  {:ok, active} = Lifecycle.transition(starting, %{event | type: :ready})
  {active, candidate}
end

prior = ready.(plan)
next = ready.(InstalledRuntime.plan(host, 2))
descriptor = F.descriptor(F.native_map())
native = F.inputs(descriptor)
{:ok, process_admission} = Admission.new(descriptor, native)
{:ok, process_plan} = Plan.new(process_admission, %{}, F.key(), fn _, _ -> :ok end)
{:ok, call} = Call.new(process_plan, Context.new!(request_id: "sample"))
payload = :binary.copy(<<0>>, 65_536)

Benchee.run(
  %{
    "admit" => fn -> {:ok, ^admission} = Admission.new(host.descriptor, host.inputs) end,
    "revalidate" => fn -> :ok = Admission.revalidate(admission, host.inputs) end,
    "refuse revoked policy" => fn ->
      {:error, %Error{code: :security_denied}} = Admission.revalidate(admission, revoked)
    end,
    "bind configuration" => fn ->
      {:ok, ^plan} = Plan.new(admission, %{}, plan.instance_key, validator)
    end,
    "switch ready generations" => fn ->
      {:ok, %{state: :draining}, %{state: :ready}} = Lifecycle.replace(prior, next, host.inputs)
    end,
    "encode 65,536 input bytes" => fn ->
      {:ok, _} = Wire.encode_request(payload, %{}, call, 1, 1000)
    end,
    "record start" => fn ->
      {:ok, %{state: :starting}} = Lifecycle.transition(lifecycle, start)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/implementation.md",
     title: "# Local admission and lifecycle values",
     description: """
     Admission and lifecycle use a parsed trusted BEAM descriptor with a single
     registration, a synthetic local deployment pin and an empty configuration.
     The refused policy differs only in its security decision. The start
     transition records a consumer observation without launching a process.
     The switch uses two ready generations. The encoder uses a synthetic
     process-codec plan and empty metadata to frame the maximum raw input.
     Measurements exclude artifact verification, external policy and I/O.
     """}
  ]
)

scalar = "1.2300"
# A root list, four nested lists and 1,019 scalars.
nodes = Enum.map([256, 256, 256, 251], &List.duplicate(0, &1))

inputs = %{
  "decimal, 6 bytes" => scalar,
  "decimal, 65,536 bytes" => String.pad_trailing(scalar, 65_536),
  "list, 1,024 nodes" => Jason.encode!(nodes)
}

{:ok, supervisor} = Task.Supervisor.start_link(max_children: 1)

try do
  supervised = fn bytes ->
    InstalledRuntime.decode(host, plan, supervisor, "sample", bytes, fn -> host.inputs end)
  end

  samples =
    for {label, bytes} <- inputs, into: %{} do
      {:ok, expected} = JSON.decode(bytes)
      {:ok, %{value: ^expected}} = supervised.(bytes)
      {:ok, _} = Value.encode(expected)
      {label, {bytes, expected}}
    end

  Benchee.run(
    %{
      "encode typed value" => fn {_, value} -> {:ok, _} = Value.encode(value) end,
      "pure JSON" => fn {bytes, _} -> {:ok, _} = JSON.decode(bytes) end,
      "registered BEAM" => fn {bytes, _} -> {:ok, _} = supervised.(bytes) end
    },
    inputs: samples,
    warmup: 1,
    time: 3,
    memory_time: 1,
    formatters: [
      Benchee.Formatters.Console,
      {Benchee.Formatters.Markdown,
       file: "bench/output/codec.md",
       title: "# Exact JSON decoding and trusted task execution",
       description: """
       The pure decoder and registered BEAM executor receive the same bytes.
       Inputs cover a small decimal, the same decimal padded to the input
       limit and a list at the node limit. The registered path uses a
       prebuilt plan with a synthetic deployment pin and an existing local
       supervisor. Each call creates a fresh deadline, checks current
       admission, starts a temporary task and validates the correlated
       result. The encoder receives the already decoded value. Allocation
       samples do not establish peak, worker or native
       memory bounds. No protocol exchange occurs.
       """}
    ]
  )

  [] = Task.Supervisor.children(supervisor)
after
  Supervisor.stop(supervisor)
end
