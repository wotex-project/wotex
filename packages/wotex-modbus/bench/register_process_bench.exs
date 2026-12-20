for source <- ~w(register_codec_fixture.ex register_process_fixture.ex register_process_driver.ex) do
  Code.require_file("../test/support/" <> source, __DIR__)
end

alias Wotex.Modbus.{
  RegisterCodec,
  RegisterCodecFixture,
  RegisterProcessDriver,
  RegisterProcessFixture
}

alias Wotex.Modbus.RegisterCodec.Host
alias Wotex.Runtime.{Codec, Context}
alias Wotex.Runtime.Codec.Beam
alias Wotex.Runtime.Implementation.Error

configuration = %{
  "registers" => 4,
  "byte_order" => "little",
  "word_order" => "little",
  "scale" => -2,
  "signed" => true
}

metadata = %{"format" => "packed-bcd-v1"}
context = Context.new!(request_id: "sample")
now = fn -> System.monotonic_time(:millisecond) end

# Both registrations are synthetic. The scripted driver uses the pure
# decoder and exchanges real wire bytes without starting a native child.
beam = RegisterCodecFixture.plan(configuration)
beam_inputs = RegisterCodecFixture.inputs(beam.admission.descriptor)
plan = RegisterProcessFixture.plan(configuration)
inputs = RegisterProcessFixture.inputs(plan.admission.descriptor)

{:ok, supervisor} = Task.Supervisor.start_link(max_children: 1)
{:ok, driver} = RegisterProcessDriver.start_link(%{})

executor =
  {Beam,
   %{
     decoder: RegisterCodec,
     contract: RegisterCodec.contract(),
     task_supervisor: supervisor,
     current_inputs: fn -> beam_inputs end,
     now: now
   }}

profile = %{
  pid: driver,
  artifact: plan.admission.descriptor.value["artifact"],
  enforcement: plan.admission.registration.value["enforcement"],
  codec_contract: RegisterCodec.contract()
}

{:ok, host} =
  Host.start_link(%{
    plan: plan,
    context: context,
    driver: {RegisterProcessDriver, %{profile: profile}},
    current_inputs: fn -> inputs end,
    now: now,
    owner: self()
  })

try do
  :ok = Host.await_ready(host)
  expected = %{"type" => "decimal", "coefficient" => "-12345678901234", "exponent" => -1}

  samples = %{
    "normalized decimal" => {<<0x0D, 0x34, 0x12, 0x90, 0x78, 0x56, 0x34, 0x12>>, {:ok, expected}},
    "signed zero refusal" => {<<0x0D, 0, 0, 0, 0, 0, 0, 0>>, {:error, :unsupported_value}}
  }

  check = fn
    {:ok, %{value: value}}, {:ok, value} -> :ok
    {:error, %Error{code: code}}, {:error, code} -> :ok
  end

  Benchee.run(
    %{
      "pure decoder" => fn {bytes, expected} ->
        ^expected = RegisterCodec.decode(bytes, metadata, configuration)
      end,
      "registered BEAM" => fn {bytes, expected} ->
        check.(Codec.decode(beam, bytes, metadata, context, executor), expected)
      end,
      "scripted Host" => fn {bytes, expected} ->
        check.(Codec.decode(plan, bytes, metadata, context, {Host, host}), expected)
      end
    },
    inputs: samples,
    warmup: 1,
    time: 3,
    memory_time: 1,
    formatters: [
      Benchee.Formatters.Console,
      {Benchee.Formatters.Markdown,
       file: "bench/output/register_process.md",
       title: "# Four signed packed-decimal registers",
       description: """
       Each request supplies eight bytes in little byte and word order.
       The decoder normalizes a negative value or refuses negative zero.
       The registered BEAM path uses one supervised worker per request.
       The scripted Host starts ready and exchanges canonical frames with
       a BEAM fixture. It checks each successful result against the original
       registers. All samples check the returned value or refusal. Memory
       measurements cover the calling process only. No native process,
       network exchange, device or startup costs are measured.
       """}
    ]
  )
after
  Host.stop(host)
  GenServer.stop(driver)
  Supervisor.stop(supervisor)
end
