defmodule Wotex.Routines.CorrespondenceAssertions do
  @moduledoc false

  use GenServer

  def init(_), do: {:ok, %{assertions: 0, errors: 0}}

  def handle_cast({:test_finished, %{state: {:failed, failures}}}, state) do
    assertions = Enum.count(failures, &match?({:error, %ExUnit.AssertionError{}, _}, &1))

    {:noreply,
     %{
       assertions: state.assertions + assertions,
       errors: state.errors + length(failures) - assertions
     }}
  end

  def handle_cast({:suite_finished, _}, state) do
    # Another formatter can finish a test with an unterminated progress dot.
    IO.puts("\nCORRESPONDENCE_ASSERTIONS=" <> JSON.encode!(state))
    {:noreply, state}
  end

  def handle_cast(_, state), do: {:noreply, state}
end

defmodule Wotex.Routines.CorrespondenceCheck do
  @moduledoc false

  @mutations [
    {"comparison_unknown", "predicate_machine.ex", "defp compare(_, _, _), do: \"unknown\"",
     "defp compare(_, _, _), do: false"},
    {"ack_completion", "receipt.ex",
     "threshold = Enum.find_index(@stages, &(&1 == node[\"completion\"]))",
     "threshold = min(1, Enum.find_index(@stages, &(&1 == node[\"completion\"])))"},
    {"parallel_branch", "execution.ex",
     "Enum.reduce_while(children, {:ok, state}, fn child, {:ok, state} ->",
     "Enum.reduce_while(Enum.take(children, 1), {:ok, state}, fn child, {:ok, state} ->"},
    {"root_deadline", "kernel.ex", "time[\"elapsed_ms\"] >= run[\"deadline_ms\"] ->", "false ->"},
    {"held_spend", "receipt.ex", "\"spent\" => spending(steps)",
     "\"spent\" => Enum.take(spending(steps), 0)"},
    {"root_gate", "execution.ex", "defp gate(_, _, _, state), do: {:ok, %{state | blocked: true}}",
     "defp gate(_, node, deadline, state), do: visit(node, deadline, state)"}
  ]

  @proposal_trace_mutations [
    {"proposal_cancel", "proposal_trace.ex", ~s|{@proposed, "cancel"} => @cancelled|,
     ~s|{@proposed, "cancel"} => @proposed|},
    {"proposal_repeat", "proposal_trace.ex", ~s|{@cancelled, "manual"} => @cancelled|,
     ~s|{@cancelled, "manual"} => @proposed|},
    {"proposal_charge", "proposal_trace.ex", ~s|before + length(transition["proposals"])|,
     ~s|length(transition["proposals"])|},
    {"proposal_stopped", "proposal_trace.ex", ~s|else: "cancelled")|, ~s|else: "running")|},
    {"proposal_value", "proposal.ex", ~s|"input" => node["input"]|,
     ~s|"input" => not node["input"]|},
    {"proposal_target", "proposal.ex", ~s|"thing_id" => binding["thing_id"]|,
     ~s|"thing_id" => "urn:other"|},
    {"proposal_mapping", "proposal.ex", ~s|"resource_roles" => binding["resource_roles"]|,
     ~s|"resource_roles" => %{}|},
    {"proposal_identity", "witness_properties.ex", ~s|step, proposal) == :ok|,
     ~s|step, proposal) != :error|},
    {"proposal_time", "trace_replay.ex", ~s| and frame["time"] === environment.time|, ""},
    {"proposal_snapshot", "trace_replay.ex", ~s|frame["snapshot"] === environment.snapshot and |,
     ""},
    {"proposal_subject", "trace_replay.ex", ~s|trace["binding"] === prepared.binding|,
     ~s|trace["binding"]["model_digest"] === prepared.binding["model_digest"]|},
    {"proposal_digest", "trace_replay.ex", ~s|if digest == trace["witness_digest"]|,
     ~s|if is_binary(digest) and is_binary(trace["witness_digest"])|},
    {"proposal_depth", "trace_replay.ex",
     ~s|min(256, min(budget["max_depth"], budget["max_transitions"]))|,
     ~s|min(256, budget["max_transitions"])|}
  ]

  @receipt_mutations [
    {"trace_literal", "receipt_trace.ex", "do: [literal], else: []", "do: [not literal], else: []"},
    {"trace_ack", "receipt_trace.ex", "receipts[\"protocol_response\"]) -> \"ack\"",
     "receipts[\"protocol_response\"]) -> \"match\""},
    {"trace_spend", "receipt_trace.ex", "length(run[\"spent\"])", "0"},
    {"trace_stopped", "receipt_trace.ex", "run[\"status\"] in @terminal",
     "run[\"status\"] in @terminal and false"},
    {"trace_handoff", "receipt_trace.ex", "receipts[\"handoff\"] != nil",
     "receipts[\"handoff\"] == nil"},
    {"trace_binding", "trace_replay.ex", "trace[\"binding\"] === prepared.binding",
     "Map.take(trace[\"binding\"], [\"model_digest\"]) == Map.take(prepared.binding, [\"model_digest\"])"},
    {"trace_time", "trace_replay.ex", " and frame[\"time\"] === environment.time", ""},
    {"trace_digest", "trace_replay.ex", "if digest == trace[\"witness_digest\"]",
     "if is_binary(digest)"}
  ]

  @parallel_trace_mutations [
    {"cut_relation", "parallel_trace.ex",
     ~s|MapSet.member?(relation, {label, edge["from"], edge["to"]})|,
     ~s|is_struct(relation, MapSet)|},
    {"cut_snapshot", "parallel_trace.ex", ~s|env.snapshot === frame["snapshot"]|,
     ~s|is_map(frame["snapshot"])|},
    {"cut_clock", "parallel_trace.ex", ~s|env.time === frame["time"]|, ~s|is_map(frame["time"])|},
    {"cut_repeated", "parallel_trace.ex", ~s|Map.get(events, label, event) === event|,
     "is_map(events)"},
    {"cut_resume", "parallel_trace.ex", ~s|event["kind"] == "resume"|,
     ~s|is_binary(event["kind"])|},
    {"cut_path", "parallel_trace.ex", ~s|event["path"] === path|, "is_list(path)"},
    {"cut_prior", "parallel_cut.ex", ~s|"busy" => busy|, ~s|"busy" => if(is_nil(busy), do: busy)|},
    {"cut_charge", "parallel_cut.ex", ~s|length(tx["run"]["spent"]) == a + b|,
     ~s|length(tx["run"]["spent"]) == max(a, b)|},
    {"cut_pending", "parallel_cut.ex", ~s|if(charge == 1, do: "reserved", else: "proposed")|,
     ~s|if(charge == 1, do: "proposed", else: "reserved")|},
    {"cut_order", "parallel_cut.ex", "== [[0], [1]]", "== [[1], [0]]"},
    {"cut_joint", "parallel_cut.ex", "~w(selected coalesced)", "~w(coalesced selected)"},
    {"cut_single", "parallel_cut.ex", ~s|defp selected("left-" <> _, [_, right]), do: [[right]]|,
     ~s|defp selected("left-" <> _, [left, _]), do: [[left]]|},
    {"cut_unknown", "parallel_cut.ex", ~s|{[0], "constraint", "unknown"}|,
     ~s|{[0], "constraint", "refused"}|},
    {"cut_selected", "parallel_cut.ex", ~s|{[1], "override", "selected"}|,
     ~s|{[0], "override", "selected"}|},
    {"cut_commitment", "parallel_cut.ex", ~s|"decision_digest" => checked["decision_digest"]|,
     ~s|"decision_digest" => checked["collection_digest"]|},
    {"cut_sequence", "parallel_trace.ex", "Enum.reverse(cuts)", "cuts"},
    {"cut_trace", "parallel_trace.ex", "Validation.hash(input.trace, input.limits)",
     "Validation.hash(witness, input.limits)"},
    {"cut_output", "parallel_trace.ex", "TraceReplay.output(result, input.budget, input.limits)",
     "TraceReplay.output(witness, input.budget, input.limits)"}
  ]

  @parallel_mutations [
    {"pair_drop", "parallel_model.ex", ~s|{"resume", from, both},|, ""},
    {"pair_literal", "parallel_model.ex", ~S|eq requested = pair(#{left}, #{right}) .|,
     ~S|eq requested = pair(#{right}, #{left}) .|},
    {"pair_order", "analysis_execution.ex", ~S|pair(#{a["input"]},#{b["input"]})|,
     ~S|pair(#{b["input"]},#{a["input"]})|},
    {"pair_width", "parallel_model.ex", ~s|program["profile"]["pending_work"] >= 2|,
     ~s|program["profile"]["pending_work"] >= 1|},
    {"pair_unconditional", "parallel_model.ex", ~s|ir["condition"] == [["literal", true]]|,
     ~s|is_list(ir["condition"])|},
    {"pair_clash", "parallel_model.ex", ~s|defp normal(false), do: "clash"|,
     ~s|defp normal(false), do: "joint"|},
    {"pair_left", "parallel_model.ex", ~s|["live", 1, b, normal]|, ~s|["live", 0, b, normal]|},
    {"pair_right", "parallel_model.ex", ~s|["live", a, 1, normal]|, ~s|["live", a, 0, normal]|},
    {"pair_eligible", "parallel_model.ex", "result in @left",
     "result in @right or result in @left"},
    {"pair_cancel", "parallel_model.ex", ~s|{"cancel", from, ["cancelled", a, b, "none"]}|,
     ~s|{"cancel", from, ["cancelled", 0, b, "none"]}|},
    {"pair_stop", "parallel_model.ex", ~s|{event, final, final}|,
     ~s|{event, final, ["live", a, b, default]}|},
    {"pair_override", "parallel_model.ex", ~s|if(normal == "joint", do: both, else: left)|,
     ~s|if(normal == "joint", do: left, else: both)|},
    {"pair_refused", "parallel_model.ex", ~s|["live", a, b, "right-refused"]|,
     ~s|["live", a, b, "right-suppressed"]|},
    {"pair_unknown", "parallel_model.ex", ~s|["live", a, b, "left-unknown"]|,
     ~s|["live", a, b, "left-suppressed"]|},
    {"pair_transitions", "parallel_model.ex", "do: 217, else: 209", "do: 216, else: 209"},
    {"pair_depth", "parallel_model.ex", "depth: 6,", "depth: 5,"}
  ]

  @condition_trace_mutations [
    {"condition_link", "trace_replay.ex", ~s|true <- edge["from"] === acc.last,|,
     ~s|true <- is_list(edge["from"]),|},
    {"condition_edge", "condition_trace.ex",
     ~s|MapSet.member?(env.relation, {edge["event"], edge["from"], edge["to"]})|,
     ~s|is_binary(edge["event"])|},
    {"condition_original", "trace_replay.ex", ~s|original === check.original|,
     ~s|is_binary(original)|},
    {"condition_clock", "condition_trace.ex", ~s|frame["time"] === env.time|,
     ~s|is_map(frame["time"])|},
    {"condition_kind", "condition_trace.ex",
     ~s|frame["event"]["kind"] === hd(String.split(edge["event"], "-"))|,
     ~s|is_binary(frame["event"]["kind"])|},
    {"condition_snapshot", "condition_trace.ex",
     ~s|snapshot === Map.merge(env.snapshot, %{"id" => id, "facts" => expected})|,
     ~s|is_map(snapshot) and is_map(expected)|},
    {"condition_identity", "condition_trace.ex", ~s|Map.get(seen, id, fact) === fact|,
     ~s|is_map(seen)|},
    {"condition_reading", "condition_trace.ex", ~s|false => "unmet"|, ~s|false => "unknown"|},
    {"condition_stale", "condition_trace.ex", ~s|"unknown" => "unknown"|, ~s|"unknown" => "unmet"|},
    {"condition_count", "condition_trace.ex", ~s|before + length(tx["proposals"])|,
     ~s|before + 2 * length(tx["proposals"])|},
    {"condition_retained", "condition_trace.ex", ~s|"condition_blocked", "proposed"|,
     ~s|"condition_blocked", "unsent"|},
    {"condition_start", "condition_trace.ex", ~s|if(count == 1, do: time)|,
     ~s|if(count == 1, do: time + 1)|},
    {"condition_subject", "trace_replay.ex", ~s|trace["binding"] === prepared.binding|,
     ~s|trace["binding"]["model_digest"] === prepared.binding["model_digest"]|},
    {"condition_witness", "trace_replay.ex", ~s|if digest == trace["witness_digest"]|,
     ~s|if is_binary(digest) and is_binary(trace["witness_digest"])|},
    {"condition_depth", "trace_replay.ex",
     ~s|min(256, min(budget["max_depth"], budget["max_transitions"]))|,
     ~s|min(256, budget["max_transitions"])|}
  ]

  @condition_mutations [
    {"condition_unknown", "condition_model.ex", "if truth == \"met\",", "if truth != \"unmet\","},
    {"condition_false", "condition_model.ex", "if truth == \"met\",", "if truth != \"unknown\","},
    {"condition_observation", "condition_model.ex", "[\"blocked\", count, truth]",
     "[\"blocked\", count, \"unmet\"]"},
    {"condition_reissue", "condition_model.ex", "[\"blocked\", count, truth]",
     "[\"blocked\", 0, truth]"},
    {"condition_cancel", "condition_model.ex",
     "{\"cancel\", from, [\"cancelled\", count, \"none\"]}",
     "{\"cancel\", from, [\"cancelled\", 0, \"none\"]}"},
    {"condition_stopped", "condition_model.ex", "{event, final, final}",
     "{event, final, [\"proposed\", 1, \"met\"]}"},
    {"condition_resume", "condition_model.ex", "~w(manual resume))", "~w(manual))"},
    {"condition_literal", "condition_model.ex", "eq requested = ", "eq requested = not "},
    {"condition_lower", "condition_model.ex", "unit[\"min\"] < threshold",
     "unit[\"min\"] <= threshold"},
    {"condition_upper", "condition_model.ex", "threshold < unit[\"max\"]",
     "threshold <= unit[\"max\"]"},
    {"condition_counts", "analysis_profile.ex", "transitions: 44,", "transitions: 43,"},
    {"condition_kernel", "execution.ex", "defp gate(true, node, deadline, state),",
     "defp gate(value, node, deadline, state) when value != false,"},
    {"condition_witness_unknown", "witness_properties.ex",
     "TransitionObservation.predicate(program[\"ir\"][\"condition\"], values) != true",
     "TransitionObservation.predicate(program[\"ir\"][\"condition\"], values) == false"},
    {"condition_witness_false", "witness_properties.ex",
     "TransitionObservation.predicate(program[\"ir\"][\"condition\"], values) != true",
     "TransitionObservation.predicate(program[\"ir\"][\"condition\"], values) == \"unknown\""}
  ]

  @delay_mutations [
    {"model_early", "delay_model.ex", "when at < delay, do:", "when at < delay - 1, do:"},
    {"model_late", "delay_model.ex", "when at >= budget, do:", "when at > budget, do:"},
    {"model_duplicate", "delay_model.ex", "sample(at, _, _, _), do: [\"proposed\", at, 1]",
     "sample(at, count, _, _), do: [\"proposed\", at, count + 1]"},
    {"model_generation", "delay_model.ex", "{\"generation\", current, [\"changed\", at, count]}",
     "{\"generation\", current, current}"},
    {"model_regression", "delay_model.ex", "{\"back\", current, [\"regressed\", at, count]}",
     "{\"back\", current, [\"changed\", at, count]}"},
    {"model_cancel", "delay_model.ex", "{\"cancel\", current, [\"cancelled\", at, count]}",
     "{\"cancel\", current, [\"cancelled\", at, 0]}"},
    {"model_deadline", "model.ex", "basis[\"timing\"][\"deadline_ms\"] >= budget - delay",
     "basis[\"timing\"][\"deadline_ms\"] >= budget - delay - 1"},
    {"kernel_early", "execution.ex", "state.time[\"elapsed_ms\"] >= ready,",
     "state.time[\"elapsed_ms\"] >= ready - 1,"},
    {"kernel_due", "execution.ex", "state.time[\"elapsed_ms\"] >= ready,",
     "state.time[\"elapsed_ms\"] > ready,"},
    {"kernel_clock", "kernel.ex", " or run[\"clock_generation\"] != time[\"clock_generation\"] ->",
     " ->"}
  ]

  @delay_trace_mutations [
    {"path_time", "delay_trace.ex", "origin[\"elapsed_ms\"] + offset",
     "origin[\"elapsed_ms\"] + offset + 1"},
    {"path_back", "delay_trace.ex", "prior[\"elapsed_ms\"] - 1", "prior[\"elapsed_ms\"] - 2"},
    {"path_generation", "delay_trace.ex", "time[key] != prior[key]", "time[key] == prior[key]"},
    {"path_prior", "trace_replay.ex", "true <- edge[\"from\"] === acc.last,",
     "true <- is_list(edge[\"from\"]),"},
    {"path_budget", "trace_replay.ex", "MapSet.size(states) <= input.budget[\"max_states\"]",
     "MapSet.size(states) < input.budget[\"max_states\"]"},
    {"path_literal", "delay_trace.ex", "{[1], expected.input}", "{[1], not expected.input}"},
    {"path_first", "delay_trace.ex", "expected.start + offset, else: first",
     "expected.start + offset, else: first || expected.start"},
    {"path_root", "delay_trace.ex", "expected.start + offset and",
     "expected.start + offset + 1 and"},
    {"path_early", "witness_properties.ex",
     "run[\"last_ms\"] < record[\"started_ms\"] + delay[\"duration_ms\"]",
     "run[\"last_ms\"] <= record[\"started_ms\"] + delay[\"duration_ms\"]"},
    {"path_deadline", "witness_properties.ex", "run[\"last_ms\"] >= run[\"deadline_ms\"]",
     "run[\"last_ms\"] > run[\"deadline_ms\"]"}
  ]

  @satisfaction_mutations [
    {"unsent_handoff", "receipt_model.ex", "@satisfied [\"completed\", 1, 0, false",
     "@satisfied [\"completed\", 1, 0, true"},
    {"unsent_charge", "receipt_model.ex", "@satisfied [\"completed\", 1, 0, false",
     "@satisfied [\"completed\", 1, 1, false"},
    {"unsent_release", "receipt_model.ex", "@satisfied_held [\"completed\", 1, 1, false",
     "@satisfied_held [\"completed\", 1, 0, false"},
    {"unsent_match", "receipt_model.ex", "@proposed, @satisfied}", "@proposed, @completed}"},
    {"unsent_stopped", "receipt_model.ex",
     "@satisfied_held [\"completed\", 1, 1, false, \"satisfied\", true]",
     "@satisfied_held [\"completed\", 1, 1, false, \"satisfied\", false]"},
    {"unsent_repeat", "receipt_model.ex", "@satisfied_held, @satisfied_held}",
     "@satisfied_held, @satisfied}"},
    {"kernel_fact", "satisfaction.ex", "fact[\"id\"] == event[\"fact_id\"]",
     "is_binary(event[\"fact_id\"])"},
    {"kernel_value", "satisfaction.ex",
     "Map.get(values, node[\"binding\"]) === {:known, node[\"input\"]}",
     "match?({:known, _}, Map.get(values, node[\"binding\"]))"},
    {"kernel_duplicate", "satisfaction.ex", "_ -> Error.refusal(:conflicting_receipt)",
     "_ -> {:ok, :duplicate}"},
    {"kernel_spend", "satisfaction.ex", "{:ok, %{run | \"steps\" => steps}}",
     "{:ok, %{run | \"steps\" => steps, \"spent\" => []}}"}
  ]

  @satisfaction_trace_mutations [
    {"fact_absent", "receipt_trace.ex",
     "Map.get(values, node[\"binding\"]) === {:known, node[\"input\"]}",
     "Map.has_key?(values, node[\"binding\"])"},
    {"fact_boolean", "receipt_trace.ex",
     "Map.get(values, node[\"binding\"]) === {:known, node[\"input\"]}",
     "match?({:known, _}, Map.get(values, node[\"binding\"]))"},
    {"fact_expiry", "observation_view.ex", "elapsed < fact[\"expires_ms\"]",
     "elapsed <= fact[\"expires_ms\"]"},
    {"fact_source", "observation_view.ex",
     "fact[\"source_epoch\"] == expected[\"source_epoch\"] and", ""},
    {"fact_replay", "observation_view.ex", "fact[\"replay\"] == \"fresh\" and", ""},
    {"fact_clock", "observation_view.ex",
     "fact[\"source_time_basis\"] == expected[\"source_time_basis\"] and\n         time[\"utc_low_ms\"]",
     "time[\"utc_low_ms\"]"},
    {"fact_frozen", "trace_replay.ex", "frame[\"snapshot\"] === environment.snapshot and ", ""},
    {"fact_duplicate", "trace_replay.ex", "Map.get(events, edge[\"event\"], event) === event",
     "is_map(event)"},
    {"fact_stage", "receipt_trace.ex", "receipts[\"satisfied\"]) -> \"satisfied\"",
     "receipts[\"satisfied\"]) -> \"match\""},
    {"fact_scope", "receipt_trace.ex", "&ReceiptModel.edge?/3",
     "&ReceiptModel.satisfaction_edge?/3"}
  ]

  @subjects ~w(scope_digest model_digest source_digest ir_digest compiler_basis behaviour_digest mapping_digest runtime_digest policy_digest time_basis_digest budget_digest)
  @completion_subjects Enum.map(@subjects, fn field ->
                         {"skip_" <> field, "analysis_request.ex",
                          ~s|matches(binding, request["binding"])|,
                          ~s|matches(Map.delete(binding, "#{field}"), Map.delete(request["binding"], "#{field}"))|}
                       end)
  @completion_mutations @completion_subjects ++
                          [
                            {"completion_states", "analysis_execution.ex", "data === expected.data",
                             ~s|put_in(data, ["counts", "states"], expected.data["counts"]["states"]) === expected.data|},
                            {"completion_transitions", "analysis_execution.ex",
                             "data === expected.data",
                             ~s|put_in(data, ["counts", "transitions"], expected.data["counts"]["transitions"]) === expected.data|},
                            {"completion_incomplete", "analysis_execution.ex",
                             "data === expected.data",
                             "Map.drop(data, ~w(execution reason counts)) === Map.drop(expected.data, ~w(execution reason counts))"},
                            {"completion_state_bound", "analysis_execution.ex",
                             ~s|selection["max_states"] >= MapSet.size(profile.states)|,
                             ~s|selection["max_states"] + 1 >= MapSet.size(profile.states)|},
                            {"completion_transition_bound", "analysis_execution.ex",
                             ~s|selection["max_transitions"] >= profile.transitions|,
                             ~s|selection["max_transitions"] + 1 >= profile.transitions|},
                            {"completion_depth", "analysis_execution.ex",
                             ~s|selection["max_depth"] >= profile.depth|,
                             ~s|selection["max_depth"] + 1 >= profile.depth|},
                            {"completion_model_bytes", "analysis_execution.ex",
                             ~s|byte_size(prepared.model["model_bytes"]) <= selection["max_model_bytes"]|,
                             ~s|byte_size(prepared.model["model_bytes"]) <= selection["max_model_bytes"] + 1|},
                            {"completion_output_bytes", "analysis_execution.ex",
                             ~s|byte_size(bytes) <= prepared.request["effective_limits"]["max_output_bytes"]|,
                             ~s|byte_size(bytes) <= prepared.request["effective_limits"]["max_output_bytes"] + 1|}
                          ]

  # Resolve the suite, its minimum and its files from one closed selection
  # in both the driver and each isolated VM.
  @precedence_mutations [
    {"missing_member", "collection.ex", "Enum.sort(digests) == Enum.sort(membership[\"programs\"])",
     "Enum.all?(digests, &(&1 in membership[\"programs\"]))"},
    {"member_generation", "collection.ex",
     "&1[\"membership_generation\"] == membership[\"generation\"] and", ""},
    {"member_programs", "collection.ex", "&1[\"active_programs\"] == membership[\"programs\"]",
     "is_list(&1[\"active_programs\"])"},
    {"missing_pending", "collection.ex",
     "|> Enum.zip(transitions)\n      |> Enum.reduce_while({:ok, [], []}",
     "|> Enum.zip(transitions)\n      |> Enum.drop(-1)\n      |> Enum.reduce_while({:ok, [], []}"},
    {"pending_reissue", "collection.ex", "if complete_pending?(input) do\n      entries",
     "if complete_pending?(input) and Enum.all?(entries, &is_nil(&1[\"prior\"][\"original\"])) do\n      entries"},
    {"omit_disposition", "arbitration.ex",
     "&%{\"step_original\" => &1[\"step_original\"], \"outcome\" => outcomes[&1[\"step_original\"]]}",
     "&%{\"step_original\" => &1[\"step_original\"], \"outcome\" => outcomes[&1[\"original\"]]}"},
    {"refusal_priority", "arbitration.ex",
     "\"refused\" -> {eligible, Map.put(outcomes, id, \"constraint-refused\")}",
     "\"refused\" -> {[{Map.take(proposal, @equivalence), proposal} | eligible], outcomes}"},
    {"unknown_priority", "arbitration.ex",
     "\"unknown\" -> {eligible, Map.put(outcomes, id, \"constraint-unknown\")}",
     "\"unknown\" -> {[{Map.take(proposal, @equivalence), proposal} | eligible], outcomes}"},
    {"override_omitted", "arbitration.ex", "domains = index_domains(selected)",
     "domains = index_domains(Enum.take(selected, 0))"},
    {"suppression_lost", "arbitration.ex", "suppressed?(\"suppressed\", _, _), do: true",
     "suppressed?(\"suppressed\", _, _), do: false"},
    {"competing_overrides", "arbitration.ex", "suppressed?(\"selected\", _, _), do: false",
     "suppressed?(\"selected\", key, domains), do: incompatible?(key, domains)"},
    {"batch_before_conflict", "arbitration.ex", "index_domains(Enum.map(groups, &elem(&1, 0)))",
     "index_domains(Enum.map(Enum.take(groups, batch_limit), &elem(&1, 0)))"},
    {"coalesced_contributor", "arbitration.ex", "Enum.reverse(grouped[&1])",
     "Enum.take(Enum.reverse(grouped[&1]), 1)"},
    {"deferred_count", "arbitration.ex", "count >= batch_limit ->", "count > batch_limit ->"},
    {"current_eligibility", "decision_arbitration.ex",
     "dispositions[p[\"step_original\"]] == %{\"constraint\" => \"allowed\", \"override\" => \"selected\"}",
     "dispositions[p[\"step_original\"]][\"override\"] == \"selected\""},
    {"current_signature", "decision_arbitration.ex",
     "@signature ~w(installed_basis operation input thing_id",
     "@signature ~w(installed_basis operation thing_id"},
    {"current_decisions", "decision_arbitration.ex",
     "equal(length(claimed), length(proposals), \"/arbitration/decisions\")",
     "equal(length(proposals), length(proposals), \"/arbitration/decisions\")"},
    {"current_group", "decision_arbitration.ex",
     "case equal(claimed, group, \"/arbitration/selected\") do",
     "case equal(hd(claimed), hd(group), \"/arbitration/selected\") do"},
    {"current_surplus", "decision_arbitration.ex",
     "remaining_selection({:ok, [], outcomes, _}), do: {:ok, outcomes}",
     "remaining_selection({:ok, extra, outcomes, _}) when length(extra) <= 1, do: {:ok, outcomes}"},
    {"current_batch", "decision_arbitration.ex",
     "equal(result[\"batch_limit\"], batch, \"/arbitration/batch_limit\")",
     "equal(batch, batch, \"/arbitration/batch_limit\")"},
    {"current_rules", "decision_arbitration.ex",
     "equal(result[\"dispositions\"], dispositions, \"/arbitration/dispositions\")",
     "equal(dispositions, dispositions, \"/arbitration/dispositions\")"},
    {"current_identity", "decision_arbitration.ex",
     "result[\"collection_digest\"],\n             collection[\"collection_digest\"],",
     "collection[\"collection_digest\"],\n             collection[\"collection_digest\"],"}
  ]

  @temporal_mutations [
    {"tick_lower", "temporal.ex", "ceil_div(query[\"from_ms\"] - start, period)",
     "ceil_div(query[\"from_ms\"] + 1 - start, period)"},
    {"tick_upper", "temporal.ex", "query[\"until_ms\"] - 1 - start", "query[\"until_ms\"] - start"},
    {"one_lower", "temporal.ex", "due >= query[\"from_ms\"]", "due > query[\"from_ms\"]"},
    {"one_upper", "temporal.ex", "due < query[\"until_ms\"]", "due <= query[\"until_ms\"]"},
    {"cursor_reuse", "temporal.ex", "Map.delete(cursor, \"next_ordinal\") == basis",
     "is_map(basis)"},
    {"scalar_retained", "temporal.ex", "occurrence === expected", "occurrence == expected"},
    {"utc_generation", "clock_basis.ex", "do: time[\"utc_generation\"]",
     "do: time[\"clock_generation\"]"},
    {"calendar_lower", "calendar.ex", "&1 >= from and &1 < until", "&1 >= from - 1 and &1 < until"},
    {"calendar_upper", "calendar.ex", "&1 >= from and &1 < until", "&1 >= from and &1 <= until"},
    {"calendar_order", "calendar.ex", "increasing?(instants) and", "is_list(instants) and"},
    {"calendar_ordinal", "calendar.ex", "and increasing?(ordinals)", "and is_list(ordinals)"},
    {"calendar_fraction", "calendar.ex",
     "elem(raw.starts_at.microsecond, 0) != elem(raw.nominal.microsecond, 0)",
     "raw.nominal == nil"},
    {"calendar_clock", "calendar.ex", "cursor.clock_generation == ClockBasis.utc_generation(time)",
     "is_map(time)"},
    {"civil_lower", "civil.ex", "DateTime.compare(raw.starts_at, from) == :lt",
     "div(DateTime.diff(raw.starts_at, from, :microsecond), 1000) < 0"},
    {"civil_upper", "civil.ex", "DateTime.compare(raw.starts_at, until) != :lt",
     "DateTime.compare(raw.starts_at, until) == :gt"},
    {"civil_date", "civil.ex", "Date.diff(date, first) not in 0..(request.query[\"days\"] - 1)",
     "Date.diff(date, first) not in -7..(request.query[\"days\"] + 7)"},
    {"civil_weekday", "civil.ex", "Date.day_of_week(date) not in request.schedule[\"weekdays\"]",
     "Date.day_of_week(date) not in 1..7"},
    {"civil_time", "civil.ex",
     "Elixir.Time.to_iso8601(NaiveDateTime.to_time(raw.nominal)) != request.schedule[\"time\"]",
     "NaiveDateTime.to_time(raw.nominal) == nil"},
    {"civil_fold_one", "civil.ex", "policy in [\"first\", \"both\"]",
     "policy in [\"first\", \"second\", \"both\"]"},
    {"civil_fold_two", "civil.ex", "policy in [\"second\", \"both\"]",
     "policy in [\"first\", \"second\", \"both\"]"},
    {"civil_fold_last", "civil.ex", "when index in 3..732", "when index in 3..733"},
    {"civil_partial", "civil.ex",
     "error -> {:halt, error}\n        end\n      end)\n      |> ordered()",
     "_ -> {:cont, {:ok, points}}\n        end\n      end)\n      |> ordered()"}
  ]

  @suites %{
    "temporal" => {28, ~w(temporal calendar_adapter civil_adapter), 60_000},
    "precedence" => {7, ~w(precedence), 240_000},
    "kernel" => {17, ~w(correspondence evaluation), 30_000},
    "proposal_trace" => {7, ~w(proposal_trace), 30_000},
    "receipt" => {8, ~w(receipt_model), 150_000},
    "delay" => {2, ~w(delay_model), 150_000},
    "delay_trace" => {7, ~w(delay_trace), 150_000},
    "satisfaction" => {4, ~w(satisfaction_model), 150_000},
    "satisfaction_trace" => {7, ~w(satisfaction_trace), 150_000},
    "parallel_trace" => {8, ~w(parallel_trace), 300_000},
    "parallel" => {7, ~w(parallel_model), 60_000},
    "condition_trace" => {8, ~w(condition_trace), 300_000},
    "condition" => {6, ~w(condition_model), 150_000},
    "completion" => {7, ~w(analysis_completion), 30_000}
  }

  def run(["--child", suite, replacement]) when is_map_key(@suites, suite) do
    Application.load(:wotex_routines)

    if replacement != "baseline" do
      previous = Code.compiler_options(ignore_module_conflict: true)

      try do
        Code.compile_file(replacement)
      after
        # Adapter fixtures must still see ordinary module diagnostics.
        Code.compiler_options(Map.to_list(previous))
      end
    end

    root = Path.expand("..", __DIR__)
    Code.require_file("test/test_helper.exs", root)

    ExUnit.configure(
      autorun: false,
      seed: 0,
      formatters: [ExUnit.CLIFormatter, Wotex.Routines.CorrespondenceAssertions]
    )

    {_, files, _} = Map.fetch!(@suites, suite)
    Enum.each(files, &Code.require_file("test/wotex/routines/#{&1}_test.exs", root))

    result = ExUnit.run()
    IO.puts("CORRESPONDENCE_RESULT=" <> JSON.encode!(result))
    System.halt(if result.failures == 0, do: 0, else: 1)
  end

  def run(["--precedence"]), do: check("precedence", @precedence_mutations)
  def run(["--temporal"]), do: check("temporal", @temporal_mutations)
  def run([]), do: check("kernel", @mutations)
  def run(["--proposal-trace"]), do: check("proposal_trace", @proposal_trace_mutations)
  def run(["--parallel-trace"]), do: check("parallel_trace", @parallel_trace_mutations)
  def run(["--parallel"]), do: check("parallel", @parallel_mutations)
  def run(["--condition-trace"]), do: check("condition_trace", @condition_trace_mutations)
  def run(["--condition"]), do: check("condition", @condition_mutations)
  def run(["--completion"]), do: check("completion", @completion_mutations)
  def run(["--receipt"]), do: check("receipt", @receipt_mutations)
  def run(["--delay"]), do: check("delay", @delay_mutations)
  def run(["--satisfaction-trace"]), do: check("satisfaction_trace", @satisfaction_trace_mutations)
  def run(["--satisfaction"]), do: check("satisfaction", @satisfaction_mutations)
  def run(["--delay-trace"]), do: check("delay_trace", @delay_trace_mutations)

  def run(_),
    do:
      raise(
        "usage: mix run --no-start bin/check_correspondence.exs [--temporal|--precedence|--proposal-trace|--receipt|--delay|--delay-trace|--satisfaction|--satisfaction-trace|--condition|--condition-trace|--parallel|--parallel-trace|--completion]"
      )

  defp check(suite, mutations) do
    baseline = execute(suite, "baseline")

    {minimum, _, _} = Map.fetch!(@suites, suite)

    ensure!(
      complete?(baseline.result) and baseline.result["total"] >= minimum,
      "incomplete baseline"
    )

    ensure!(baseline.status == 0 and baseline.result["failures"] == 0, "baseline failed")
    IO.puts("baseline: #{baseline.result["total"]} tests passed")

    scratch =
      Path.join(
        System.tmp_dir!(),
        "routines-correspondence-#{Base.url_encode64(:crypto.strong_rand_bytes(12), padding: false)}"
      )

    File.mkdir!(scratch)

    try do
      Enum.each(mutations, &mutation(&1, scratch, suite, baseline.result["total"]))
    after
      File.rm_rf!(scratch)
    end

    IO.puts("#{length(mutations)} behavioral mutations caught by executed assertions")
  end

  defp complete?(result) do
    is_integer(result["total"]) and result["total"] > 0 and is_integer(result["failures"]) and
      result["skipped"] == 0 and result["excluded"] == 0
  end

  defp mutation({name, filename, from, to}, scratch, suite, total) do
    source = File.read!(Path.expand("../lib/wotex/routines/#{filename}", __DIR__))
    ensure!(length(String.split(source, from)) == 2, "mutation site changed: #{name}")
    path = Path.join(scratch, filename)
    File.write!(path, String.replace(source, from, to, global: false))
    run = execute(suite, path)

    ensure!(
      complete?(run.result) and run.status == 1 and run.result["total"] == total and
        run.result["failures"] > 0,
      "mutation survived or harness failed: #{name}"
    )

    ensure!(
      run.assertions["assertions"] == run.result["failures"] and run.assertions["errors"] == 0,
      "mutation did not fail exclusively through assertions: #{name}"
    )

    IO.puts("#{name}: #{run.result["failures"]} asserting failures")
  end

  defp execute(suite, replacement) do
    executable = System.find_executable("elixir") || raise "Elixir executable unavailable"
    paths = Enum.flat_map(:code.get_path(), &["-pa", List.to_string(&1)])
    arguments = paths ++ [Path.expand(__ENV__.file), "--child", suite, replacement]
    task = Task.async(fn -> System.cmd(executable, arguments, stderr_to_stdout: true) end)

    {_, _, timeout} = Map.fetch!(@suites, suite)

    case Task.yield(task, timeout) || Task.shutdown(task, :brutal_kill) do
      {:ok, {output, status}} -> parse(output, status)
      _ -> raise "correspondence process timed out"
    end
  end

  defp parse(output, status) do
    result =
      output |> String.split("\n") |> Enum.find(&String.starts_with?(&1, "CORRESPONDENCE_RESULT="))

    ensure!(result != nil, "correspondence compile/process failure")

    assertions =
      output
      |> String.split("\n")
      |> Enum.find(&String.starts_with?(&1, "CORRESPONDENCE_ASSERTIONS="))

    ensure!(assertions != nil, "assertion formatter failed")

    %{
      output: output,
      status: status,
      assertions:
        assertions |> String.replace_prefix("CORRESPONDENCE_ASSERTIONS=", "") |> JSON.decode!(),
      result: result |> String.replace_prefix("CORRESPONDENCE_RESULT=", "") |> JSON.decode!()
    }
  end

  defp ensure!(true, _), do: :ok
  defp ensure!(false, message), do: raise(message)
end

Wotex.Routines.CorrespondenceCheck.run(System.argv())
