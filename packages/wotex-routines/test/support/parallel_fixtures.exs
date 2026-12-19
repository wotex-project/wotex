Code.require_file("continuation_fixtures.exs", __DIR__)
Code.require_file("trace_fixtures.exs", __DIR__)

defmodule Wotex.Routines.Test.ParallelFixtures do
  @moduledoc false

  alias Wotex.Routines.{Model, ParallelTrace}
  alias Wotex.Routines.Test.ContinuationFixtures, as: F
  alias Wotex.Routines.Test.TraceFixtures, as: T

  @initial ["fresh", 0, 0, "none"]

  @spec vector() :: map()
  def vector do
    :wotex_routines
    |> :code.priv_dir()
    |> List.to_string()
    |> Path.join("vectors/wro-04-parallel-pending.json")
    |> File.read!()
    |> JSON.decode!()
  end

  @spec example(list(), 1 | 2) :: map()
  def example([a, b], grammar) do
    root = %{
      "id" => "pair",
      "kind" => "parallel",
      "branches" => [F.effect("left", a), F.effect("right", b)]
    }

    c = F.compile(F.fixture(), %{"steps" => root})

    if grammar == 1,
      do: c,
      else: %{
        c
        | time:
            Map.merge(c.time, %{"format" => "wotex.routines.time@2", "utc_generation" => "utc:1"})
      }
  end

  # Follow only selected or coalesced contributors for a held receipt.
  # Each disposition row is independent of the production rule generator.
  @spec graph(map(), map()) :: map()
  def graph(runner, sample) do
    [a, b] = sample["inputs"]
    column = if a == b, do: 0, else: 1
    policy = Map.new(runner["policy"], fn {name, row} -> {name, Enum.at(row, column)} end)
    env = %{policy: policy, runner: runner}
    visit(:queue.from_list([@initial]), %{@initial => []}, [], env)
  end

  defp visit(queue, paths, edges, env) do
    case :queue.out(queue) do
      {:empty, _} ->
        forward = Map.new(paths, fn {state, path} -> {state, Enum.reverse(path)} end)
        %{paths: forward, edges: Enum.reverse(edges)}

      {{:value, current}, rest} ->
        next = outgoing(current, env)
        {todo, paths} = discover(next, current, rest, paths)
        visit(todo, paths, Enum.reverse(next, edges), env)
    end
  end

  defp discover(next, current, rest, paths) do
    prefix = Map.fetch!(paths, current)

    Enum.reduce(next, {rest, paths}, fn edge, {queue, seen} = acc ->
      target = edge["to"]

      if Map.has_key?(seen, target),
        do: acc,
        else: {:queue.in(target, queue), Map.put(seen, target, [edge | prefix])}
    end)
  end

  defp outgoing(@initial, env),
    do: [edge(@initial, "manual", ["live", 0, 0, env.policy["manual"]])]

  defp outgoing(["cancelled" | _] = final, env),
    do: Enum.map(env.runner["stopped_events"], &edge(final, &1, final))

  defp outgoing(["live", l, r, result] = from, env) do
    resolutions =
      for {label, decision} <- env.policy, do: edge(from, label, ["live", l, r, decision])

    receipts =
      for {outcome, index} <- Enum.with_index(env.runner["outcomes"][result]),
          outcome in ~w(selected coalesced) do
        [a, b] = List.replace_at([l, r], index, 1)
        event = Enum.at(env.runner["held_events"], index)
        edge(from, event, ["live", a, b, env.policy["resume"]])
      end

    [edge(from, "cancel", ["cancelled", l, r, "none"]) | resolutions ++ receipts]
  end

  defp edge(from, label, to), do: %{"from" => from, "event" => label, "to" => to}

  @spec model([boolean()], 1 | 2) :: map()
  def model(inputs, grammar) do
    vector = vector()
    runner = vector["runner"]
    sample = Enum.find(runner["cases"], &(&1["inputs"] == inputs))
    c = example(inputs, grammar)
    {:ok, model} = Model.compile(c.program, vector["scope"], c.profile, c.limits)
    request = T.request(model, c.time, {25, sample["labelled_edge_count"], 524_288})
    Map.merge(c, %{model: model, request: request, graph: graph(runner, sample)})
  end

  @spec sample(map(), [String.t()], String.t()) :: map()
  def sample(c, labels, property \\ "proposal_once") do
    edges = path(c.graph, labels)
    frames = Enum.map(labels, &frame(c, &1))
    T.sample(c, "wotex.routines.parallel.trace@1", edges, frames, property)
  end

  @spec replay(map()) :: {:ok, map()} | {:error, Wotex.Routines.Error.t()}
  def replay(c),
    do: ParallelTrace.replay(c.model, c.request, c.trace, c.frames, c.profile, c.limits)

  @spec path(map(), [String.t()]) :: list()
  def path(graph, events) do
    {path, _} =
      Enum.map_reduce(events, @initial, fn event, state ->
        edge = Enum.find(graph.edges, &(&1["from"] == state and &1["event"] == event))
        {edge, Map.fetch!(edge, "to")}
      end)

    path
  end

  @spec frame(map(), String.t()) :: map()
  def frame(c, label) do
    event =
      case label do
        "hold-left" -> held(c, 0)
        "hold-right" -> held(c, 1)
        "manual" -> c.event
        "cancel" -> %{c.event | "kind" => "cancel"}
        _ -> %{c.event | "kind" => "resume"}
      end

    %{"event" => event, "snapshot" => c.snapshot, "time" => c.time}
  end

  defp held(c, index) do
    Map.merge(c.event, %{
      "kind" => "admission",
      "path" => [index],
      "outcome" => "held",
      "ref" => "hold:#{index}"
    })
  end

  @spec input(map(), map(), map() | nil) :: map()
  def input(c, frame, run) do
    %{
      "format" => "wotex.routines.collection-input@2",
      "time" => frame["time"],
      "membership" => %{
        "generation" => c.snapshot["membership_generation"],
        "programs" => [c.program.data["ir_digest"]]
      },
      "entries" => [
        %{
          "program" => c.program.data,
          "event" => frame["event"],
          "snapshot" => frame["snapshot"],
          "prior" => %{"original" => run, "busy" => nil, "edge" => nil}
        }
      ]
    }
  end

  @spec dispositions(String.t(), list()) :: map()
  def dispositions(event, proposals) do
    Map.new(proposals, fn p ->
      {constraint, override} = rules(event, p["path"])
      {p["step_original"], %{"constraint" => constraint, "override" => override}}
    end)
  end

  defp rules("unknown-left", [0]), do: {"unknown", "none"}
  defp rules("refuse-right", [1]), do: {"refused", "none"}
  defp rules("prefer-left", [0]), do: {"allowed", "selected"}
  defp rules("prefer-right", [1]), do: {"allowed", "selected"}
  defp rules("suppress-left", [0]), do: {"allowed", "suppressed"}
  defp rules("suppress-right", [1]), do: {"allowed", "suppressed"}
  defp rules(_, _), do: {"allowed", "none"}
end
