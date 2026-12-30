for source <- ~w(contract installation evidence runner) do
  Code.require_file("../../../bin/qualification/#{source}.exs", __DIR__)
end

defmodule Wotex.Zigbee.QualificationTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Zigbee.Check.Qualification.{Contract, Evidence, Runner}

  @moduletag :tmp_dir

  test "closed plan shape binds installation, synthetic firmware and both ordered samples" do
    inventory = fixture("inventory")
    assert :ok = Contract.validate!(inventory)
    assert ^inventory = Contract.decode(Contract.encode(inventory))

    for %{"field" => path, "value" => value} <- fixture("mutations") do
      keys =
        for field <- String.split(path, ".") do
          case Integer.parse(field) do
            {index, ""} -> Access.at(index)
            _ -> field
          end
        end

      assert_raise MatchError, fn -> Contract.validate!(put_in(inventory, keys, value)) end
    end

    plan = fixture("plan")
    manifest = Map.take(plan, ~w(source_commit runner_sha256 peer_sha256))
    assert_raise MatchError, fn -> Contract.plan(inventory, manifest) end
    digest = Contract.digest(Contract.encode(manifest))
    bound = Map.put(inventory, "installation_sha256", digest)
    assert Contract.plan(bound, manifest) == %{plan | "inventory" => bound}
  end

  test "the inventory version selects the wire targets without weakening the first version" do
    data = fixture("inventory-v2")
    assert :ok = Contract.validate!(data)
    assert_raise MatchError, fn -> Contract.validate!(%{data | "version" => 1}) end
    assert :ok = Contract.validate!(%{fixture("inventory") | "version" => 2})

    for type <- 0..255 do
      changed = put_in(data, ["samples", Access.at(0), "type"], type)

      if type in 0x18..0x31 or type in [0x10, 0x41, 0x42] do
        assert Contract.validate!(changed) == :ok
      else
        assert_raise MatchError, fn -> Contract.validate!(changed) end
      end
    end

    for {field, low, high} <- [
          {"remote_endpoint", 1, 240},
          {"profile_id", 0, 65_535},
          {"cluster", 0, 65_535},
          {"attribute_id", 0, 65_535},
          {"manufacturer", 0, 65_535}
        ] do
      for value <- [low, high] do
        assert Contract.validate!(put_in(data, ["samples", Access.at(1), field], value)) == :ok
      end

      for change <- [
            &Map.delete(&1, field),
            &Map.put(&1, field, low - 1),
            &Map.put(&1, field, high + 1),
            &Map.put(&1, field, "1"),
            &Map.put(&1, "extra", 0)
          ] do
        changed = update_in(data, ["samples", Access.at(1)], change)
        assert_raise MatchError, fn -> Contract.validate!(changed) end
      end
    end
  end

  test "a version 2 observation binds the worker input and independent peer selector" do
    data = fixture("inventory-v2")
    [main, _] = data["samples"]
    plan = %{fixture("plan") | "inventory" => data}
    context = %{plan: plan, pin: Contract.digest(Contract.encode(plan))}
    bytes = Contract.worker_input(context, "mains")

    assert Contract.decode(bytes) == %{
             "sample" => main,
             "version" => 2,
             "plan_sha256" => context.pin,
             "inventory_sha256" => data["inventory_sha256"]
           }

    assert Contract.decode(Contract.worker_input(context, "loss")) == %{}
    events = List.insert_at(fixture("sample")["events"], 3, ["unrelated", 4])
    events = List.insert_at(events, 4, ["unrelated", 5])
    counters = Evidence.recount(main, events, String.duplicate("a", 64), 2)

    data = %{
      "events" => events,
      "counters" => counters,
      "input_sha256" => Contract.digest(bytes),
      "selector_sha256" => Contract.digest(<<1, 4, 1, 2, 7, 0, 0, 0x25, 0>>)
    }

    assert %{"observed" => "accepted"} = Evidence.record(context, 4, 100, data, "released")

    for {source, ordinal, observation} <- [
          {context, 5, data},
          {%{context | pin: String.duplicate("a", 64)}, 4, data},
          {context, 4, Map.delete(data, "selector_sha256")},
          {context, 4, %{data | "input_sha256" => data["selector_sha256"]}},
          {context, 4, %{data | "events" => List.delete_at(events, 4)}},
          {context, 4,
           %{data | "selector_sha256" => Contract.digest(<<1, 4, 1, 2, 7, 0, 0, 0x25, 1, 0, 0>>)}}
        ] do
      assert_raise MatchError, fn ->
        Evidence.record(source, ordinal, 100, observation, "released")
      end
    end
  end

  test "duplicate keys, floats and over-budget JSON are invalid before a device is selected" do
    for bytes <- [
          ~S({"a":1,"\u0061":2}),
          ~S({"a":{"b":1,"b":2}}),
          "1.0",
          "true false",
          <<255>>,
          String.duplicate(" ", 65_537),
          Contract.encode(List.duplicate(0, 1024)),
          "[[[[[[[[0]]]]]]]]"
        ] do
      refute accepted?(bytes)
    end
  end

  test "inventory and output must be canonical, private, exclusive and unaliased", %{tmp_dir: temp} do
    root = Path.join(temp, "workspace")
    File.mkdir!(root)
    File.chmod!(root, 0o700)
    path = Path.join(root, "inventory.json")
    data = Contract.encode(fixture("inventory"))
    Contract.write!(path, data)
    assert_raise File.Error, fn -> Contract.write!(path, data) end
    :ok = File.ln_s(path, path <> "-link")
    assert_raise MatchError, fn -> Contract.read!(path <> "-link") end
    assert_raise MatchError, fn -> Contract.read!(root <> "/./inventory.json") end
    :ok = File.ln(path, path <> "-alias")
    assert_raise MatchError, fn -> Contract.read!(path) end
    File.chmod!(root, 0o755)
    assert_raise MatchError, fn -> Contract.private!(root) end

    for argv <- [
          [],
          ["--help"],
          ["plan", path, path],
          ["physical", path, root],
          ["simulate", path, "bad", root],
          ["verify", path, "bad", root, "--extra"]
        ] do
      assert {2, _} = Runner.command(argv)
    end
  end

  test "both edges count and an unmet minimum or a tighter gap cannot pass" do
    %{"events" => events, "counters" => expected} = fixture("sample")
    [sample, _] = fixture("inventory")["samples"]
    cohort = expected["cohort_sha256"]
    assert ^expected = Evidence.recount(sample, events, cohort)

    for invalid <- [%{sample | "max_gap_ms" => 295}, %{sample | "minimum_reports" => 5}] do
      refute Evidence.recount(invalid, events, cohort)["within_limits"]
    end

    for invalid <- [
          [],
          tl(events),
          Enum.reverse(events),
          List.replace_at(events, 2, ["reports", 1])
        ] do
      assert_raise MatchError, fn -> Evidence.recount(sample, invalid, cohort) end
    end
  end

  test "offline verification rejects a forged pass, cleanup loss, transplant, extra or absent record",
       %{tmp_dir: dir} do
    File.chmod!(dir, 0o700)
    plan = fixture("plan")
    context = %{directory: dir, plan: plan, pin: Contract.digest(Contract.encode(plan))}
    assert {1, %{"cases" => rows}} = Evidence.verdict(context)
    assert Enum.all?(rows, &(&1["status"] == "not_run"))

    for {checks, ordinal} <- Enum.with_index([2, 2, 1, "mains", "sleepy", 6, 13], 1) do
      data = example(plan, checks)
      record = Evidence.record(context, ordinal, 100, data, "released")
      assert Evidence.retain!(context, record, data)
    end

    assert {1, _} = Evidence.verdict(context)
    assert :ok = Evidence.finish!(context)
    assert {0, %{"physical_cases" => physical}} = Evidence.verdict(context)
    assert Enum.all?(physical, &(&1["status"] == "not_run"))
    assert {1, _} = Evidence.verdict(%{context | pin: String.duplicate("e", 64)})
    file = Path.join(dir, "mains.json")
    bytes = File.read!(file)
    record = Contract.decode(bytes)

    for changed <- [
          %{record | "cleanup" => "unknown"},
          %{record | "ordinal" => 2},
          put_in(record, ["counters", "longest_gap_ms"], 1),
          Map.put(record, "status", "passed")
        ] do
      File.write!(file, Contract.encode(changed))
      assert {1, _} = Evidence.verdict(context)
    end

    File.write!(file, bytes)
    File.cp!(file, file <> ".duplicate")
    assert {1, _} = Evidence.verdict(context)
    File.rm!(file <> ".duplicate")
    File.rm!(file)
    assert {1, _} = Evidence.verdict(context)
  end

  defp example(_, count) when is_integer(count), do: %{"checks" => count}

  defp example(plan, role) do
    sample = Enum.find(plan["inventory"]["samples"], &(&1["role"] == role))
    %{"events" => events} = fixture("sample")
    %{"events" => events, "counters" => Evidence.recount(sample, events, String.duplicate("f", 64))}
  end

  defp fixture(file) do
    Path.expand("../../support/qualification/#{file}.json", __DIR__)
    |> File.read!()
    |> Contract.decode()
  end

  defp accepted?(bytes) do
    Contract.decode(bytes)
    true
  rescue
    _ -> false
  end
end
