defmodule Wotex.Streams.ValuesTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Streams.{Control, Descriptor, Frame, Limits, Result, Status}

  @vector JSON.decode!(File.read!("priv/vectors/session.json"))
  @limits @vector["limits"]
  @descriptor @vector["descriptor"]
  @frame Map.put(@vector["frame"], "payload", Base.decode16!(@vector["payload_hex"]))
  @status @vector["status"]
  @control @vector["control"]
  @result Map.merge(Map.take(@control, ~w(request_id request_sequence)), %{
            "session_id" => @descriptor["id"],
            "session_epoch" => @status["session_epoch"],
            "disposition" => "reported",
            "status" => @status,
            "error" => nil
          })

  test "every field is mandatory and unknown fields and forged structs refuse" do
    for {value, check} <- [
          {@limits, &Limits.new/1},
          {@descriptor, &Descriptor.new(&1, @limits)},
          {@frame, &Frame.new(&1, @descriptor, @limits)},
          {@control, &Control.new(&1, @limits)},
          {@status, &Status.new(&1, @descriptor, @limits)},
          {@result, &Result.new(&1, @control, @descriptor, @limits)}
        ] do
      assert {:ok, ^value} = check.(value)
      for key <- Map.keys(value), do: assert({:error, _} = check.(Map.delete(value, key)))

      for bad <- [nil, 0, Map.put(value, "canary", "lost"), Map.put(value, :__struct__, URI)] do
        assert {:error, %{"code" => "invalid_input", "path" => []}} = check.(bad)
      end
    end
  end

  test "all ceilings, dependent budgets, exact encoded bytes and bounded traversal" do
    maxima = JSON.decode!(File.read!("priv/schemas/stream.json"))["limits"]
    assert {:ok, ^maxima} = Limits.new(maxima)

    for {key, ceiling} <- maxima, bad <- [0, -1, ceiling + 1, 1.0, nil] do
      assert {:error, _} = Limits.new(Map.put(maxima, key, bad))
    end

    for {key, value} <- [{"max_pending_controls", 3}, {"guard_ttl_ms", 49}] do
      assert {:error, _} = Descriptor.new(@descriptor, Map.put(@limits, key, value))
    end

    bytes = byte_size(JSON.encode!(@descriptor))
    assert {:ok, _} = Descriptor.new(@descriptor, Map.put(@limits, "max_control_bytes", bytes))

    for {key, limit} <- [{"max_depth", 2}, {"max_nodes", 4}, {"max_control_bytes", bytes - 1}] do
      assert {:error, _} = Descriptor.new(@descriptor, Map.put(@limits, key, limit))
    end

    for bad <- [[nil | :bad], List.duplicate(0, 1024), %{"nested" => true}, %{false => "x"}] do
      assert {:error, _} = Descriptor.new(Map.put(@descriptor, "tracks", bad), @limits)
    end
  end

  test "identities, rational rates, sorted references, variable roles and malformed text" do
    [track] = @descriptor["tracks"]
    ref = @descriptor["profile"]
    other = Map.put(ref, "id", "urn:example:spectrum")
    assert {:ok, _} = Descriptor.new(Map.put(@descriptor, "requires", [ref, other]), @limits)

    for {key, bad} <- [
          {"tracks", [track, track]},
          {"tracks", []},
          {"revision", "18446744073709551616"},
          {"id", String.duplicate("F", 32)},
          {"requires", [ref, ref]},
          {"requires", [other, ref]},
          {"profile", Map.put(ref, "sha256", "Z")},
          {"profile", Map.put(ref, "version", "1.00.0")},
          {"custody_ref", <<255>>},
          {"custody_ref", "one\0two"},
          {"custody_ref", String.duplicate("x", 129)}
        ] do
      assert {:error, _} = Descriptor.new(Map.put(@descriptor, key, bad), @limits)
    end

    for t <- [
          put_in(track, ["clock", "rate_d"], 2),
          Map.put(track, "role", "relative"),
          Map.put(track, "maximum_frame_bytes", 17)
        ] do
      assert {:error, _} = Descriptor.new(Map.put(@descriptor, "tracks", [t]), @limits)
    end
  end

  test "frame size, clocks, canonical integer endpoints and declared flags" do
    frame =
      Map.merge(@frame, %{
        "sequence" => "18446744073709551615",
        "payload" => :binary.copy(<<0>>, 12)
      })

    frame = put_in(frame, ["received_at", "monotonic_us"], "-9223372036854775808")
    assert {:ok, ^frame} = Frame.new(frame, @descriptor, @limits)

    assert {:error, %{"code" => "capacity"}} =
             Frame.new(Map.put(frame, "payload", :binary.copy("a", 13)), @descriptor, @limits)

    assert {:error, %{"code" => "unsupported_format"}} =
             Frame.new(Map.put(frame, "stream_id", @descriptor["id"]), @descriptor, @limits)

    no_clock = put_in(@descriptor, ["tracks", Access.at(0), "clock"], nil)
    assert {:error, %{"code" => "clock_lost"}} = Frame.new(frame, no_clock, @limits)
    assert {:ok, _} = Frame.new(Map.put(frame, "source_ticks", nil), no_clock, @limits)

    for v <- ["00", "-0", "-1", "+1", 1, "1x", "", String.duplicate("9", 21)] do
      assert {:error, _} = Frame.new(Map.put(frame, "sequence", v), @descriptor, @limits)
    end

    for flags <- [["end", "end"], ["keyframe", "configuration"], ["decoded"]] do
      assert {:error, _} = Frame.new(Map.put(frame, "flags", flags), @descriptor, @limits)
    end
  end

  test "status and results recheck stream, identity, error paths and aggregate credit" do
    [stream] = @status["streams"]
    a = Map.put(stream, "queued_bytes", 8)
    b = Map.merge(stream, %{"stream_id" => String.duplicate("9", 32), "queued_bytes" => 4})
    [track] = @descriptor["tracks"]
    descriptor = Map.put(@descriptor, "tracks", [track, Map.put(track, "id", b["stream_id"])])
    status = Map.put(@status, "streams", [a, b])
    assert {:ok, _} = Status.new(status, descriptor, @limits)
    assert {:error, %{"code" => "stale_basis"}} = Status.new(status, @descriptor, @limits)

    assert {:error, _} =
             Status.new(
               put_in(status, ["streams", Access.at(1), "queued_bytes"], 5),
               descriptor,
               @limits
             )

    error = %{"code" => "source_lost", "path" => ["tracks", 0]}
    assert {:ok, _} = Status.new(Map.put(status, "error", error), descriptor, @limits)

    assert {:error, _} =
             Status.new(
               Map.put(status, "error", %{error | "path" => ["canary"]}),
               descriptor,
               @limits
             )

    assert {:ok, _} =
             Status.new(
               put_in(@status, ["streams", Access.at(0), "remote_tail", "bound_us"], "0"),
               @descriptor,
               @limits
             )

    for bad <- [
          Map.put(@result, "request_sequence", "2"),
          Map.put(@result, "status", nil),
          put_in(@result, ["status", "session_epoch"], @descriptor["id"])
        ] do
      assert {:error, %{"code" => "protocol_error"}} =
               Result.new(bad, @control, @descriptor, @limits)
    end

    renew = Map.merge(@control, %{"operation" => "renew", "payload" => %{"lease_ms" => 60_000}})
    assert {:ok, _} = Control.new(renew, @limits)
    assert {:error, _} = Control.new(put_in(renew, ["payload", "lease_ms"], 60_001), @limits)
    assert {:error, _} = Control.new(Map.put(renew, "operation", "start"), @limits)
  end
end
