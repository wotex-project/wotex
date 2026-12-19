defmodule Wotex.Modbus.RegisterTranscript do
  @moduledoc false

  import ExUnit.Assertions
  import ExUnit.Callbacks, only: [start_supervised!: 2]

  alias Wotex.Modbus.{RegisterCodec, RegisterProcessDriver, RegisterProcessFixture}
  alias Wotex.Modbus.RegisterCodec.Host
  alias Wotex.Runtime.{Codec, Context}
  alias Wotex.Runtime.Codec.Wire
  alias Wotex.Runtime.Implementation.Error

  @metadata %{"format" => "packed-bcd-v1"}
  @signed %{
    "registers" => 1,
    "byte_order" => "big",
    "word_order" => "big",
    "signed" => true,
    "scale" => -2
  }
  @reversed %{
    "registers" => 4,
    "byte_order" => "little",
    "word_order" => "little",
    "signed" => false,
    "scale" => 32_767
  }

  @spec capture() :: [[{binary(), binary() | nil}]]
  def capture do
    [
      record(@signed, 3, [
        {<<0x12, 0x3D>>, @metadata, decimal("-123", -2)},
        {<<0xA1, 0x3C>>, @metadata, :invalid_input},
        {<<0x12, 0x3C>>, %{"format" => "other"}, :unsupported_format},
        {<<0, 0x0D>>, @metadata, :unsupported_value},
        {<<0x12, 0x0C>>, @metadata, decimal("12", -1)}
      ]),
      record(@reversed, 4, [
        {<<0x56, 0x34, 0x12, 0x90, 0x78, 0x56, 0x34, 0x12>>, @metadata,
         decimal("1234567890123456", 32_767)},
        {<<0x10, 0::56>>, @metadata, :unsupported_value},
        {<<0::64>>, @metadata, decimal("0", 0)}
      ])
    ]
  end

  # Observe the actual Host boundary without changing the scripted driver.
  # The hardware-free fixture uses synthetic registration and custody receipts.
  defp record(config, generation, cases) do
    plan = RegisterProcessFixture.plan(config, generation: generation)
    driver = start_supervised!({RegisterProcessDriver, %{observer: self()}}, id: make_ref())
    trace = :trace.session_create(__MODULE__, self(), [])

    try do
      1 = :trace.process(trace, driver, true, [:send, :receive])
      host = start_supervised!({Host, options(driver, plan)}, id: make_ref())
      assert :ok = Host.await_ready(host)
      assert_receive {:claimed, ^driver, ^host, channel}, 1_000

      for {{input, metadata, expected}, seq} <- Enum.with_index(cases, 1) do
        request_id = "reader/µ/#{generation}/#{seq}"
        context = Context.new!(request_id: request_id)
        result = Codec.decode(plan, input, metadata, context, {Host, host})
        check_output(result, request_id, plan.instance_key, expected)
      end

      monitor = Process.monitor(host)
      assert :ok = Host.stop(host)
      assert_receive {:DOWN, ^monitor, :process, ^host, :normal}, 1_000
      refute GenServer.call(driver, :snapshot).resources
      ack = :trace.delivered(trace, driver)
      assert_receive {:trace_delivered, ^driver, ^ack}, 1_000
      transcript = pairs(driver, host, channel)
      verify(transcript, plan, cases)
      transcript
    after
      :trace.session_destroy(trace)
    end
  end

  defp options(driver, plan) do
    inputs = RegisterProcessFixture.inputs(plan.admission.descriptor)

    profile = %{
      pid: driver,
      artifact: plan.admission.descriptor.value["artifact"],
      enforcement: plan.admission.registration.value["enforcement"],
      codec_contract: RegisterCodec.contract()
    }

    %{
      plan: plan,
      context: Context.new!(request_id: "startup"),
      owner: self(),
      driver: {RegisterProcessDriver, %{profile: profile, returns: %{}}},
      current_inputs: fn -> inputs end,
      now: fn -> 100 end
    }
  end

  defp check_output(result, id, key, expected) when is_map(expected) do
    assert {:ok, %{request_id: ^id, instance_key: ^key, value: ^expected}} = result
  end

  defp check_output(result, _, _, code), do: assert({:error, %Error{code: ^code}} = result)

  defp pairs(driver, host, channel) do
    frames = collect(driver, host, channel, [])
    [{:write, stop} | _] = Enum.reverse(frames)
    assert {:ok, %{"type" => "stop"}} = Wire.decode(stop)

    frames
    |> Enum.chunk_every(2)
    |> Enum.map(fn
      [{:write, request}, {:reply, reply}] -> {request, reply}
      [{:write, ^stop}] -> {stop, nil}
    end)
  end

  defp collect(driver, host, channel, acc) do
    receive do
      {:trace, ^driver, :receive, {:"$gen_call", _, {:write, ^channel, bytes}}} ->
        collect(driver, host, channel, [{:write, bytes} | acc])

      {:trace, ^driver, :send, {:wotex_modbus_codec, ^channel, {:stdout, bytes}}, ^host} ->
        collect(driver, host, channel, [{:reply, bytes} | acc])
    after
      0 -> Enum.reverse(acc)
    end
  end

  defp verify([{hello, ready} | frames], plan, cases) do
    assert length(frames) == length(cases) + 1
    assert {:ok, %{"type" => "hello"} = startup} = Wire.decode(hello)
    assert startup["generation"] == plan.instance_key.generation
    assert startup["configuration"] == plan.configuration
    assert startup["configuration_sha256"] == plan.configuration_sha256
    assert startup["descriptor_sha256"] == plan.admission.descriptor.sha256
    assert {:ok, %{"type" => "ready"}} = Wire.decode(ready)

    for {{{input, metadata, _}, {request, reply}}, seq} <-
          Enum.with_index(Enum.zip(cases, frames), 1) do
      id = "reader/µ/#{plan.instance_key.generation}/#{seq}"

      assert {:ok,
              %{"type" => "decode", "seq" => ^seq, "request_id" => ^id, "metadata" => ^metadata} =
                frame} = Wire.decode(request)

      assert frame["bytes"]["base64"] == Base.encode64(input)
      assert frame["budget_ms"] in 1..1000
      assert {:ok, %{"seq" => ^seq, "request_id" => ^id}} = Wire.decode(reply)
    end
  end

  defp decimal(coefficient, exponent),
    do: %{"type" => "decimal", "coefficient" => coefficient, "exponent" => exponent}
end
