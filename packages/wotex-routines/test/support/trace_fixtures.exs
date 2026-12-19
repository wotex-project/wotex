defmodule Wotex.Routines.Test.TraceFixtures do
  @moduledoc false

  alias Wotex.Routines.Model

  # The independent vector lists edges in breadth-first order, so the first
  # path to each state is also one of its shortest paths.
  @spec paths(map()) :: map()
  def paths(runner) do
    initial = hd(runner["states"])

    runner["edges"]
    |> Enum.reduce(%{initial => []}, fn edge, found ->
      path = Map.fetch!(found, edge["from"])
      Map.put_new(found, edge["to"], [edge | path])
    end)
    |> Map.new(fn {state, path} -> {state, Enum.reverse(path)} end)
  end

  # Assemble the complete request independently from the production checker.
  @spec request(Model.t(), map(), {pos_integer(), pos_integer(), pos_integer()}) :: map()
  def request(model, time, {states, transitions, output}) do
    program = model.data["program"]
    context = program["context"]

    runtime = %{
      "ex_maude_version" => "0.5.0",
      "ex_maude_digest" => digest("selected package closure"),
      "executable_digest" => digest("selected interpreter"),
      "executable_version" => "3.5.1",
      "parser_version" => "ex_maude.search-run.v3",
      "backend" => "port"
    }

    limits = %{
      "total_ms" => 1000,
      "max_states" => states,
      "max_transitions" => transitions,
      "max_depth" => 16,
      "max_model_bytes" => 65_536,
      "max_output_bytes" => output
    }

    binding = %{
      "scope_digest" => model.data["scope_digest"],
      "model_digest" => model.data["model_digest"],
      "source_digest" => program["source_digest"],
      "ir_digest" => program["ir_digest"],
      "compiler_basis" => context["compiler_basis"],
      "behaviour_digest" => hash(context["bases"]),
      "mapping_digest" => hash(Map.take(context, ~w(registry bindings))),
      "runtime_digest" => hash(runtime),
      "policy_digest" => model.data["scope"]["policy_digest"],
      "time_basis_digest" => hash(time),
      "budget_digest" => hash(limits)
    }

    %{
      "format" => "wotex.routines.analysis.request@1",
      "binding" => binding,
      "effective_limits" => limits,
      "runtime" => runtime,
      "time_basis" => time
    }
  end

  @spec sample(map(), String.t(), list(), list(), String.t()) :: map()
  def sample(c, format, edges, frames, property) do
    program = c.model.data["program"]

    witness = %{
      "format" => "wotex.routines.witness@1",
      "program_digest" => program["ir_digest"],
      "source_digest" => program["source_digest"],
      "compiler_basis" => program["context"]["compiler_basis"],
      "initial" => %{"edge" => nil, "runs" => []},
      "property" => property,
      "max_originals" => 1,
      "max_steps" => length(frames),
      "frames" => frames
    }

    trace = %{
      "format" => format,
      "binding" => c.request["binding"],
      "property" => property,
      "edges" => edges,
      "witness_digest" => hash(witness)
    }

    Map.merge(c, %{trace: trace, frames: frames, witness: witness})
  end

  @spec rehash(map(), list()) :: map()
  def rehash(c, frames) do
    witness = %{c.witness | "frames" => frames}
    %{c | frames: frames, witness: witness, trace: %{c.trace | "witness_digest" => hash(witness)}}
  end

  @spec rebind(map(), map()) :: map()
  def rebind(c, changes) do
    budget = Map.merge(c.request["effective_limits"], changes)
    binding = %{c.trace["binding"] | "budget_digest" => hash(budget)}
    request = %{c.request | "effective_limits" => budget, "binding" => binding}
    %{c | request: request, trace: %{c.trace | "binding" => binding}}
  end

  @spec hash(term()) :: String.t()
  def hash(value) do
    {:ok, bytes} = Wotex.JSON.encode(value)
    digest(bytes)
  end

  @spec digest(binary()) :: String.t()
  def digest(bytes), do: "sha256:" <> Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
end
