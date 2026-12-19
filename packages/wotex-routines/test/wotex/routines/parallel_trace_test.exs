Code.require_file("../../support/parallel_fixtures.exs", __DIR__)

defmodule Wotex.Routines.ParallelTraceTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Arbitration, Collection, Decision, Error, ProposalTrace, Witness}
  alias Wotex.Routines.Test.ParallelFixtures, as: P
  alias Wotex.Routines.Test.TraceFixtures, as: T

  setup_all do
    root = List.to_string(:code.priv_dir(:wotex_routines))

    schema =
      root
      |> Path.join("schemas/wro-04-parallel-trace.schema.json")
      |> File.read!()
      |> JSON.decode!()
      |> ExJsonSchema.Schema.resolve()

    nested =
      root
      |> Path.join("schemas/wro-04-witness.schema.json")
      |> File.read!()
      |> JSON.decode!()
      |> ExJsonSchema.Schema.resolve()

    %{schema: schema, witness: nested}
  end

  @tag timeout: 120_000
  test "all input pairs and claims retain the exact Witness and charge each contributor once",
       ctx do
    labels =
      ~w(manual prefer-right hold-right prefer-right hold-right prefer-left hold-left cancel resume)

    vector = P.vector()

    for sample <- vector["runner"]["cases"], grammar <- [1, 2] do
      c = P.model(sample["inputs"], grammar)

      for property <- vector["scope"]["claims"] do
        run = P.sample(c, labels, property)
        assert :ok = ExJsonSchema.Validator.validate(ctx.schema, run.trace)
        assert {:ok, direct} = Witness.replay(c.program, run.witness, c.profile, c.limits)
        assert {:ok, result} = P.replay(run)
        assert :ok = ExJsonSchema.Validator.validate(ctx.schema, result)
        assert :ok = ExJsonSchema.Validator.validate(ctx.witness, result["witness"])
        assert result["trace_digest"] == T.hash(run.trace)
        assert result["witness"] === direct
        assert length(result["cuts"]) == 9

        assert Enum.map(direct["transitions"], &length(&1["run"]["spent"])) == [
                 0,
                 0,
                 1,
                 1,
                 1,
                 1,
                 2,
                 2,
                 2
               ]

        refute direct["reproduced"]
      end
    end
  end

  test "the cut digests cover precisely the supplied collection, verified decision and arbitration",
       ctx do
    c = P.model([true, false], 2)

    labels =
      ~w(manual prefer-right hold-right unknown-left refuse-right suppress-left suppress-right cancel)

    run = P.sample(c, labels)
    assert {:ok, result} = P.replay(run)
    cut = hd(result["cuts"])

    for other <- [
          Map.delete(result, "trace_digest"),
          Map.put(result, "admitted", true),
          %{result | "cuts" => []},
          %{result | "cuts" => List.duplicate(cut, 257)},
          %{result | "cuts" => [Map.delete(cut, "arbitration_digest")]},
          %{result | "cuts" => [Map.put(cut, "authority", true)]},
          put_in(result, ["witness", "property"], "condition_required")
        ] do
      refute ExJsonSchema.Validator.valid?(ctx.schema, other)
    end

    cuts = Enum.zip([labels, run.frames, result["witness"]["transitions"], result["cuts"]])

    Enum.reduce(cuts, nil, fn {label, frame, tx, cut}, previous ->
      point = P.input(c, frame, previous)
      active = if previous && previous["status"] == "running", do: previous
      input = put_in(point, ["entries", Access.at(0), "prior", "busy"], active)
      assert {:ok, collection} = Collection.evaluate(input, c.profile, c.limits)
      dispositions = P.dispositions(label, collection.data["proposals"])

      assert {:ok, arbitration} =
               Arbitration.decide(collection, dispositions, 1, c.profile, c.limits)

      assert {:ok, decision} = Decision.new(collection, c.profile, c.limits)

      assert cut == %{
               "decision_digest" => decision.data["decision_digest"],
               "collection_digest" => collection.data["collection_digest"],
               "arbitration_digest" => T.hash(arbitration)
             }

      tx["run"]
    end)
  end

  test "only the policy and arbitration commitments change on an otherwise identical resume" do
    c = P.model([false, true], 1)

    labels =
      ~w(resume unknown-left refuse-right suppress-left suppress-right prefer-left prefer-right)

    results =
      for label <- labels do
        assert {:ok, replay} = P.replay(P.sample(c, ["manual", label]))
        replay
      end

    assert length(Enum.uniq_by(results, & &1["trace_digest"])) == length(labels)
    assert length(Enum.uniq_by(results, & &1["witness"])) == 1
    assert length(Enum.uniq_by(results, &hd(&1["cuts"]))) == 1

    last = Enum.map(results, &List.last(&1["cuts"]))
    assert length(Enum.uniq_by(last, & &1["collection_digest"])) == 1
    assert length(Enum.uniq_by(last, & &1["decision_digest"])) == 1
    assert length(Enum.uniq_by(last, & &1["arbitration_digest"])) == length(labels)
  end

  test "opposing inputs cannot accept a joint decision or a receipt for the unselected path", ctx do
    c = P.model([true, false], 1)
    run = P.sample(c, ~w(manual prefer-left hold-left))
    [first, override, hold] = run.trace["edges"]

    for edges <- [
          [%{first | "to" => ["live", 0, 0, "joint"]}, override, hold],
          [first, %{override | "event" => "prefer-right"}, hold],
          [first, override, %{hold | "to" => ["live", 0, 1, "clash"]}],
          [first, override, %{hold | "event" => "hold-right"}],
          [first, override, %{hold | "to" => ["live", 1.0, 0, "clash"]}],
          [first, override, %{hold | "from" => ["live", 0, 0, "right-refused"]}]
        ] do
      assert {:error, %Error{code: :parallel_trace_mismatch}} =
               P.replay(put_in(run.trace["edges"], edges))
    end

    early = %{hold | "from" => first["to"]}
    illegal = put_in(run.trace["edges"], [first, early])
    changed = P.sample(c, ~w(manual resume))
    frames = [hd(run.frames), List.last(run.frames)]
    illegal = T.rehash(%{changed | trace: illegal.trace}, frames)
    assert {:error, %Error{code: :parallel_trace_mismatch}} = P.replay(illegal)

    extra = put_in(run.trace["edges"], [Map.put(first, "extra", nil), override, hold])
    refute ExJsonSchema.Validator.valid?(ctx.schema, extra.trace)
    assert {:error, %Error{code: :unknown_field}} = P.replay(extra)
    assert {:error, %Error{code: :invalid_parallel_trace}} = P.replay(%{run | frames: []})
  end

  test "receipt path, outcome and identity survive a recomputed Witness digest" do
    run = P.sample(P.model([false, false], 1), ~w(manual hold-left hold-left cancel))
    [first, held, repeated, cancelled] = run.frames

    for other <- [
          put_in(repeated["event"]["ref"], "replacement"),
          put_in(repeated["event"]["path"], [1]),
          put_in(repeated["event"]["outcome"], "refused"),
          put_in(repeated["event"]["kind"], "handoff")
        ] do
      assert {:error, %Error{code: :parallel_trace_mismatch}} =
               P.replay(T.rehash(run, [first, held, other, cancelled]))
    end

    # The label binds a valid branch before concrete receipt decoding.
    # An opposite valid branch is also rejected by later status checks.
    for path <- [[2], [], [0, 0], [1]] do
      wrong = put_in(held["event"]["path"], path)

      assert {:error, %Error{code: :parallel_trace_mismatch}} =
               P.replay(T.rehash(run, [first, wrong, wrong, cancelled]))
    end
  end

  test "one snapshot, original and clock are required through cancellation" do
    run = P.sample(P.model([true, true], 2), ~w(manual cancel resume))
    [first, cancelled, last] = run.frames

    for changed <- [
          put_in(last["event"]["original"], "new"),
          put_in(last["event"]["kind"], "manual"),
          put_in(last["snapshot"]["id"], "later"),
          put_in(last["time"]["elapsed_ms"], 21),
          put_in(last["time"]["utc_generation"], "other")
        ] do
      assert {:error, %Error{code: :parallel_trace_mismatch}} =
               P.replay(T.rehash(run, [first, cancelled, changed]))
    end

    more = Enum.map(run.frames, &put_in(&1["snapshot"]["active_programs"], []))
    assert {:error, %Error{code: :unsupported_model_scope}} = P.replay(T.rehash(run, more))

    shifted = Enum.map(run.frames, &put_in(&1["time"]["elapsed_ms"], 21))
    assert {:error, %Error{code: :parallel_trace_mismatch}} = P.replay(T.rehash(run, shifted))
  end

  test "the complete request, property, profile and Witness are mandatory" do
    run = P.sample(P.model([false, true], 2), ~w(manual unknown-left hold-right))

    for key <- Map.keys(run.trace["binding"]) do
      assert {:error, %Error{code: :stale_analysis_binding}} =
               P.replay(put_in(run.trace["binding"][key], T.digest("other")))
    end

    assert {:error, %Error{code: :stale_witness}} =
             P.replay(put_in(run.trace["witness_digest"], T.digest("unrelated")))

    assert {:error, %Error{code: :unsupported_value}} =
             P.replay(put_in(run.trace["property"], "completion_evidence"))

    assert {:error, %Error{code: :unsupported_model_scope}} =
             ProposalTrace.replay(
               run.model,
               run.request,
               run.trace,
               run.frames,
               run.profile,
               run.limits
             )

    other = P.model([true, false], 2)

    assert {:error, %Error{code: :stale_analysis_binding}} =
             P.replay(%{run | model: other.model, request: other.request})
  end

  test "the output budget includes all cut commitments and duplicates charge depth" do
    run = P.sample(P.model([false, false], 2), ~w(manual resume hold-left hold-left cancel))
    assert {:ok, result} = P.replay(run)
    {:ok, bytes} = Wotex.JSON.encode(result)
    {:ok, witness} = Wotex.JSON.encode(result["witness"])
    assert byte_size(bytes) > byte_size(witness)

    bounds = %{
      "max_states" => 4,
      "max_depth" => 5,
      "max_transitions" => 5,
      "max_model_bytes" => byte_size(run.model.data["model_bytes"]),
      "max_output_bytes" => byte_size(bytes)
    }

    exact = T.rebind(run, bounds)
    assert {:ok, checked} = P.replay(exact)
    assert checked["trace_digest"] == T.hash(exact.trace)
    refute checked["trace_digest"] == result["trace_digest"]
    assert checked == %{result | "trace_digest" => checked["trace_digest"]}

    for {key, value} <- bounds do
      assert {:error, %Error{code: :analysis_bound}} = P.replay(T.rebind(run, %{key => value - 1}))
    end

    assert {:error, %Error{code: :analysis_bound}} =
             P.replay(T.rebind(run, %{"max_output_bytes" => byte_size(witness)}))
  end
end
