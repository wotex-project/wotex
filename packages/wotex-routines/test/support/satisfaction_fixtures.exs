Code.require_file("continuation_fixtures.exs", __DIR__)

defmodule Wotex.Routines.Test.SatisfactionFixtures do
  @moduledoc false

  alias Wotex.Routines.Test.ContinuationFixtures, as: F

  @spec vector() :: map()
  def vector do
    :wotex_routines
    |> :code.priv_dir()
    |> List.to_string()
    |> Path.join("vectors/wro-04-satisfaction-prefix.json")
    |> File.read!()
    |> JSON.decode!()
  end

  @spec example(boolean(), 1 | 2) :: map()
  def example(value, grammar) do
    c = F.compile(F.fixture(), %{"steps" => F.effect("apply", value)})
    basis = hd(c.context["bases"])

    fact =
      Map.merge(c.corpus["fact"], %{
        "id" => "current:1",
        "thing_id" => c.context["bindings"]["actuator"]["thing_id"],
        "affordance_name" => basis["affordance"]["name"],
        "value" => value,
        "unit" => nil,
        "profile_digest" => basis["semantic_digest"],
        "source_id" => "device:1"
      })

    snapshot =
      c.snapshot
      |> put_in(["facts", "actuator"], fact)
      |> put_in(["binding_bases", "actuator", "source_time_basis"], fact["source_time_basis"])

    time =
      case grammar do
        1 -> c.time
        2 -> Map.merge(c.time, %{"format" => "wotex.routines.time@2", "utc_generation" => "utc:1"})
      end

    Map.merge(c, %{snapshot: snapshot, time: time, contract: basis["evidence"]["report_contract"]})
  end

  @spec event(map(), String.t()) :: map()
  def event(c, name) when name in ~w(manual cancel), do: %{c.event | "kind" => name}

  def event(c, name) do
    base = Map.merge(c.event, %{"ref" => "receipt:" <> name, "path" => []})
    Map.merge(base, fields(c, name))
  end

  defp fields(_, name) when name in ~w(held refused),
    do: %{"kind" => "admission", "outcome" => name}

  defp fields(_, "handoff"), do: %{"kind" => "handoff"}

  defp fields(c, "satisfied"),
    do: %{"kind" => "satisfied", "fact_id" => "current:1", "report_contract" => c.contract}

  defp fields(c, name) when name in ~w(match ack failed unknown) do
    %{
      "kind" => "result",
      "stage" => if(name == "match", do: "reported_match", else: "protocol_response"),
      "outcome" => if(name in ~w(failed unknown), do: name, else: "accepted"),
      "report_contract" => if(name == "match", do: c.contract)
    }
  end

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
end
