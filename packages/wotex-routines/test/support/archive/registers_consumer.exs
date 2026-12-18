defmodule RegistersConsumerTest do
  @moduledoc false

  use ExUnit.Case, async: true
  alias Wotex.Modbus
  alias Wotex.Profiles.{Capture, Compiler, Interpreter, Projection}

  @reviewed %{
    "profile_sha256" => "1d0377a9df165b83f423517882ff2ec830a87fbccb58f700e191e1fb28db55aa",
    "closure_sha256" => "aec8811fb9c0f14e85f55a37afc19c9929063ca318ffa875662bb16e8ad60fc3",
    "capture_digest" => "ab07da1b9299fda4aa0ab19c865d361c7c47a76c56a442c1eb1733238ea1cfda"
  }

  test "a TCP peer supplies counts and pascals to an installation without Routines" do
    refute Code.ensure_loaded?(Wotex.Routines.Input)
    v = Jason.decode!(File.read!("pressure.json"))
    limits = v["reader_limits"]
    invalid = put_in(v, ["profile", "fingerprint", Access.at(0), "operator"], "prefix")
    revised = put_in(v, ["profile", "version"], "1.0.1")
    replaced = replace_capture(v, limits)
    fail_read = fn -> flunk("unreviewed model reached the TCP peer") end

    refute :code.is_loaded(Modbus)
    assert {:error, %{code: :invalid_input, path: "/fingerprint/0"}} = read(invalid, fail_read)
    assert {:error, :review_required} = read(revised, fail_read)
    assert {:error, :review_required} = read(replaced, fail_read)
    refute :code.is_loaded(Modbus)

    assert {:ok, projection, plan, words} = read(v, &read_peer/0)
    assert :code.is_loaded(Modbus)

    assert [
             %{"channel_id" => "counts", "selector" => %{"register" => 4}},
             %{"channel_id" => "engineering", "selector" => %{"register" => 5}}
           ] = plan["channel_plans"]

    assert {:error, %{code: :input_limit}} =
             Compiler.compile(
               v["profile"],
               v["closure"],
               v["capture"],
               Map.put(limits, "max_channels", 1)
             )

    {:ok, next} = Compiler.compile(v["profile"], v["closure"], replaced["capture"], limits)
    assert words == [40, 83, 65_535]

    for {word, index} <- Enum.with_index(words) do
      channel = Enum.at(plan["channel_plans"], rem(index, 2))
      <<signed::signed-16>> = <<word::16>>
      report = report(plan, channel["channel_id"], signed, index)
      assert {:ok, proposal} = Interpreter.project(projection, report, limits)
      assert proposal["unit"] == hd(v["closure"]["definitions"])["unit"]
      assert proposal["source_time"] == nil
      assert proposal["receipt_time"] == report["receipt_time"]
      assert proposal["channel_id"] == channel["channel_id"]
      assert {:error, %{code: :stale_basis}} = Interpreter.project(next, report, limits)

      if index == 2 do
        assert proposal["normalized_value"] == %{"type" => "null"}
        assert proposal["quality"] == "invalid"
        assert proposal["quality_reason"] == "profile_sentinel"
      else
        assert proposal["normalized_value"] == %{"type" => "sint", "value" => "83"}
        assert proposal["quality"] == "usable"
        assert proposal["quality_reason"] == nil
      end
    end
  end

  defp read(v, acquire) do
    limits = v["reader_limits"]

    with {:ok, projection} <- Compiler.compile(v["profile"], v["closure"], v["capture"], limits),
         {:ok, plan} <- Projection.to_map(projection, limits),
         true <- Map.take(plan, Map.keys(@reviewed)) === @reviewed do
      {:ok, projection, plan, acquire.()}
    else
      false -> {:error, :review_required}
      {:error, _} = refusal -> refusal
    end
  end

  defp replace_capture(v, limits) do
    fields =
      v["capture"]
      |> Map.delete("digest")
      |> Map.put("capture_epoch", String.duplicate("d", 32))

    {:ok, digest} = Capture.digest(fields, hd(v["closure"]["bindings"]), limits)

    Map.put(v, "capture", Map.put(fields, "digest", digest))
  end

  defp report(plan, channel, value, index) do
    plan
    |> Map.take(~w(profile_sha256 binding capture_epoch))
    |> Map.merge(%{
      "channel_id" => channel,
      "source_ref" => "register-block",
      "source_epoch" => String.duplicate("e", 32),
      "sequence" => nil,
      "source_time" => nil,
      "receipt_time" => %{
        "epoch" => String.duplicate("f", 32),
        "monotonic_us" => Integer.to_string(1000 + div(index, 2))
      },
      "continuity" => "unknown",
      "quality" => "usable",
      "quality_reason" => nil,
      "value" => %{"type" => "sint", "value" => Integer.to_string(value)}
    })
  end

  defp read_peer do
    {:ok, listener} = :gen_tcp.listen(0, [:binary, active: false, ip: {127, 0, 0, 1}])
    {:ok, port} = :inet.port(listener)
    peer = Task.async(fn -> serve(listener) end)

    try do
      {:ok, session} = Modbus.connect(host: "127.0.0.1", port: port, timeout: 2000)

      try do
        assert {:ok, [counts, direct]} = Modbus.read_holding_registers(session, 4, 2)
        assert {:ok, [sentinel]} = Modbus.read_holding_registers(session, 4, 1)
        [counts, direct, sentinel]
      after
        Modbus.disconnect(session)
      end
    after
      :gen_tcp.close(listener)
      Task.await(peer, 5000)
    end
  end

  defp serve(listener) do
    {:ok, socket} = :gen_tcp.accept(listener, 2000)

    try do
      {:ok, <<id::16, 0::16, 6::16, 1, 3, 4::16, 2::16>>} = :gen_tcp.recv(socket, 12, 2000)
      :ok = :gen_tcp.send(socket, <<id::16, 0::16, 7::16, 1, 3, 4, 40::16, 83::16>>)
      {:ok, <<next::16, 0::16, 6::16, 1, 3, 4::16, 1::16>>} = :gen_tcp.recv(socket, 12, 2000)
      :ok = :gen_tcp.send(socket, <<next::16, 0::16, 5::16, 1, 3, 2, 255, 255>>)
      assert {:error, :closed} = :gen_tcp.recv(socket, 0, 2000)
    after
      :gen_tcp.close(socket)
    end
  end
end
