defmodule PressureConsumerTest do
  @moduledoc false

  use ExUnit.Case, async: true
  alias Wotex.Modbus.{Codec, Command}
  alias Wotex.Profiles.{Capture, Compiler, Interpreter}
  alias Wotex.Routines.InputMapping

  test "independent register captures retain pressure even when a routine cannot represent it" do
    v = Jason.decode!(File.read!("pressure.json"))
    limits = v["reader_limits"]
    [rule] = v["profile"]["fingerprint"]
    invalid = Map.put(v["profile"], "fingerprint", [%{rule | "operator" => "prefix"}])
    refute :code.is_loaded(Codec)

    assert {:error, %{code: :invalid_input, path: "/fingerprint/0"}} =
             Compiler.check(invalid, v["closure"], limits)

    refute :code.is_loaded(Codec)
    {:ok, projection} = Compiler.compile(v["profile"], v["closure"], v["capture"], limits)

    assert projection.data["profile_sha256"] ==
             "1d0377a9df165b83f423517882ff2ec830a87fbccb58f700e191e1fb28db55aa"

    assert length(projection.data["channel_plans"]) == limits["max_channels"]

    assert {:error, %{code: :input_limit}} =
             Compiler.check(v["profile"], v["closure"], Map.put(limits, "max_channels", 1))

    capture = Map.put(v["capture"], "capture_epoch", String.duplicate("1", 32))

    {:ok, digest} =
      Capture.digest(Map.delete(capture, "digest"), hd(v["closure"]["bindings"]), limits)

    {:ok, fresh} =
      Compiler.compile(v["profile"], v["closure"], Map.put(capture, "digest", digest), limits)

    for {id, register, adu, expected} <- [
          {"counts", 4, "0007000000050103020028", "83"},
          {"engineering", 5, "0007000000050103020053", "83"},
          {"counts", 4, "000700000005010302FFFF", nil}
        ] do
      {:ok, command} = Command.new(:read_holding_registers, register, 1)
      {:ok, frame, ""} = Codec.decode(Base.decode16!(adu))
      assert :code.is_loaded(Codec)
      assert {:error, %{code: :response_mismatch}} = Codec.response(frame, command, 8)
      assert {:ok, [word]} = Codec.response(frame, command, 7)
      signed = if word >= 32_768, do: word - 65_536, else: word
      report = report(projection.data, id, signed)
      assert {:ok, result} = Interpreter.project(projection, report, limits)
      assert {:error, %{code: :stale_basis}} = Interpreter.project(fresh, report, limits)
      assert result["source_time"] == nil
      assert result["receipt_time"] == report["receipt_time"]
      assert result["unit"]["dimension"] == [-1, 1, -2, 0, 0, 0, 0]
      assert result["unit"]["quantity_kind"] == "urn:example:quantity:pressure"

      if expected do
        assert result["normalized_value"] == %{"type" => "sint", "value" => expected}
        assert result["quality"] == "usable"
        assert result["quality_reason"] == nil
        refuse_mapping(result)
      else
        assert result["normalized_value"] == %{"type" => "null"}
        assert result["quality"] == "invalid"
        assert result["quality_reason"] == "profile_sentinel"
      end
    end
  end

  defp report(plan, id, value) do
    Map.merge(Map.take(plan, ~w(binding profile_sha256 capture_epoch)), %{
      "channel_id" => id,
      "source_ref" => "stored-response",
      "source_epoch" => String.duplicate("b", 32),
      "source_time" => nil,
      "sequence" => nil,
      "receipt_time" => %{"epoch" => String.duplicate("a", 32), "monotonic_us" => "-99"},
      "continuity" => "retained",
      "quality" => "usable",
      "quality_reason" => nil,
      "value" => %{"type" => "sint", "value" => Integer.to_string(value)}
    })
  end

  defp refuse_mapping(proposal) do
    v = Jason.decode!(File.read!("input.json"))

    mapping =
      v["mapping"]
      |> Map.delete("sha256")
      |> Map.merge(Map.take(proposal, ~w(profile_sha256 closure_sha256 capture_digest channel_id)))
      |> Map.put("semantic_ref", proposal["semantic"])
      |> Map.put("external_unit", proposal["unit"])

    assert {:error, %{code: :incompatible_dimension}} =
             InputMapping.digest(mapping, v["registry"], v["limits"])
  end
end
