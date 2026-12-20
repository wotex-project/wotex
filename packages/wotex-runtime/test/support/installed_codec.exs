defmodule InstalledCodecTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Runtime.{Codec, Context}
  alias Wotex.Runtime.Codec.{Call, JSON, Result, Value, Wire}
  alias Wotex.Runtime.Implementation.{Admission, Error, Plan}
  alias Wotex.Runtime.TestSupport.ImplementationFactory, as: F

  @vectors_sha256 "2ad13a796e4ac0c79f8e4fb82415722b288c22b3eec46810a221eace03933aec"

  setup_all do
    bytes = File.read!(Path.expand("../support/codec_json_vectors.json", __DIR__))
    assert digest(bytes) == @vectors_sha256
    assert %{"format" => "wotex-runtime.codec-json-v1", "cases" => cases} = :json.decode(bytes)
    assert length(cases) == 57
    assert length(Enum.uniq_by(cases, & &1["id"])) == 57

    assert Enum.frequencies_by(cases, & &1["error"]) == %{
             nil => 29,
             "invalid_input" => 17,
             "unsupported_value" => 7,
             "output_limit" => 4
           }

    host = InstalledRuntime.install(InstalledRuntime.deployment())
    assert host.contract["sha256"] == digest(bytes)
    {:ok, host: host, cases: cases}
  end

  test "independent canonical bytes and refusals hold across two installed instances", %{
    host: host,
    cases: cases
  } do
    routes = [route(host, "primary", 1), route(host, "secondary", 7)]
    trace = :trace.session_create(__MODULE__, self(), [])

    try do
      for {supervisor, _} <- routes do
        1 = :trace.process(trace, supervisor, true, [:procs])
      end

      tasks =
        for {supervisor, plan} <- routes do
          Task.async(fn ->
            for row <- cases do
              result = decode(host, supervisor, plan, row["id"], row["input"])
              check_row(row, result, host, plan)
            end
          end)
        end

      assert [first, second] = Task.await_many(tasks, 30_000)
      assert first === second
      for {supervisor, _} <- routes, do: assert_starts(trace, supervisor, length(cases))
    after
      :trace.session_destroy(trace)
    end
  end

  test "the facade refuses oversized inputs and a changed contract before any task", %{host: host} do
    {supervisor, plan} = route(host, "boundary", 3)
    changed = put_in(host, [:contract, "sha256"], String.duplicate("0", 64))
    exact = "1" <> String.duplicate(" ", 65_535)
    over = exact <> " "
    trace = :trace.session_create(__MODULE__, self(), [])

    try do
      1 = :trace.process(trace, supervisor, true, [:procs])
      {:ok, call} = Call.new(plan, Context.new!(request_id: "preflight"))
      assert :ok = Codec.validate_request(exact, %{}, call)
      assert {:error, %Error{code: :invalid_input}} = Codec.validate_request(over, %{}, call)
      assert {:error, %Error{code: :invalid_metadata}} = Codec.validate_request(exact, nil, call)
      assert {:error, :output_limit} = JSON.decode(over)

      assert {:error, %Error{code: :invalid_input, phase: :admission}} =
               decode(host, supervisor, plan, "over", over)

      assert {:error, %Error{code: :schema_mismatch}} =
               decode(changed, supervisor, plan, "foreign", exact)

      assert_starts(trace, supervisor, 0)
      assert {:ok, result} = decode(host, supervisor, plan, "exact", exact)
      assert result.value === %{"type" => "sint", "value" => "1"}
      assert_starts(trace, supervisor, 1)
    after
      :trace.session_destroy(trace)
    end
  end

  test "an installed binding respects its process frame ceiling without starting a child" do
    # Synthetic admission inputs exercise encoding only.
    expected =
      ~s({"budget_ms":5,"bytes":{"base64":"AQ==","type":"bytes"},"metadata":{},"request_id":"r","seq":1,"type":"decode","v":1}) <>
        "\n"

    limit = byte_size(expected)
    d = F.descriptor(put_in(F.native_map(), ["limits", "frame_bytes"], limit))
    inputs = F.inputs(d)
    {:ok, admission} = Admission.new(d, inputs)
    {:ok, plan} = Plan.new(admission, %{}, F.key(), fn _, _ -> :ok end)
    {:ok, call} = Call.new(plan, Context.new!(request_id: "r"))
    assert {:ok, ^expected} = Wire.encode_request(<<1>>, %{}, call, 1, 5)

    assert {:error, %Error{code: :invalid_input}} =
             Wire.encode_request(<<1, 2, 3, 4>>, %{}, call, 1, 5)

    {:ok, frame} = Wire.decode(expected)
    assert {:ok, ^expected} = Wire.encode(frame, limit)
    {:ok, wire} = Wire.new(%{frame_bytes: limit, queue_bytes: 2 * limit})
    assert {:ok, [], partial} = Wire.feed_one(wire, binary_part(expected, 0, limit - 1))
    assert {:ok, [^frame], ^wire} = Wire.feed_one(partial, "\n")
    assert {:error, %Error{code: :protocol_fault}} = Wire.feed_one(partial, "\n{")
  end

  defp route(host, id, generation) do
    spec = Supervisor.child_spec({Task.Supervisor, max_children: 1}, id: id)
    {start_supervised!(spec), InstalledRuntime.plan(host, generation, id)}
  end

  defp decode(host, supervisor, plan, id, input) do
    InstalledRuntime.decode(host, plan, supervisor, id, input, fn -> host.inputs end)
  end

  defp check_row(%{"expected" => value} = row, returned, host, plan) do
    expected = %Result{
      value: value,
      descriptor_sha256: host.descriptor.sha256,
      deployment: host.inputs.policy.value["deployment"],
      contract_id: host.contract["id"],
      contract_sha256: @vectors_sha256,
      configuration_sha256: plan.configuration_sha256,
      binding: host.descriptor.value["binding"],
      instance_key: plan.instance_key,
      request_id: row["id"]
    }

    assert {:ok, ^expected} = returned, row["id"]
    assert {:ok, ^value} = JSON.decode(row["input"]), row["id"]
    assert {:ok, canonical} = Value.encode(expected.value)
    assert canonical === row["canonical"], row["id"]
    assert digest(canonical) == row["sha256"], row["id"]
    canonical
  end

  defp check_row(%{"error" => error} = row, returned, _, _) do
    assert {:error, %Error{phase: :decode, class: :permanent, code: code}} = returned, row["id"]
    assert Atom.to_string(code) == error, row["id"]
    assert {:error, ^code} = JSON.decode(row["input"]), row["id"]
    code
  end

  defp assert_starts(trace, supervisor, expected) do
    ack = :trace.delivered(trace, supervisor)
    assert_receive {:trace_delivered, ^supervisor, ^ack}, 1_000

    for _ <- List.duplicate(:worker, expected) do
      assert_received {:trace, ^supervisor, :spawn, worker, _}
      refute Process.alive?(worker)
    end

    refute_received {:trace, ^supervisor, :spawn, _, _}
    assert Task.Supervisor.children(supervisor) == []
  end

  defp digest(data), do: :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)
end
