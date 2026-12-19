defmodule Wotex.Routines.ParallelCut do
  @moduledoc false

  alias Wotex.Routines.{Arbitration, Collection, Decision, Error, Validation}

  @ordinary %{"constraint" => "allowed", "override" => "none"}
  @changes %{
    "unknown-left" => {[0], "constraint", "unknown"},
    "refuse-right" => {[1], "constraint", "refused"},
    "suppress-left" => {[0], "override", "suppressed"},
    "suppress-right" => {[1], "override", "suppressed"},
    "prefer-left" => {[0], "override", "selected"},
    "prefer-right" => {[1], "override", "selected"}
  }

  @outcomes %{
    "none" => [],
    "joint" => ~w(selected coalesced),
    "clash" => ~w(conflict conflict),
    "left-unknown" => ~w(constraint-unknown selected),
    "right-refused" => ~w(selected constraint-refused),
    "left-suppressed" => ~w(override-suppressed selected),
    "right-suppressed" => ~w(selected override-suppressed)
  }

  # Recompute the full pending cut, including contributors from earlier
  # transitions. Independently verify the decision before retaining hashes.
  @doc false
  @spec check(map(), map(), map(), map(), map() | nil) :: {:ok, map()} | {:error, Error.t()}
  def check(input, edge, frame, tx, prior) do
    point = point(input.program, frame, prior)

    with {:ok, collection} <- Collection.evaluate(point, input.profile, input.limits),
         [%{"result" => ^tx}] <- collection.data["transitions"],
         true <- retained?(edge, tx, collection.data),
         {:ok, decision} <- Decision.new(collection, input.profile, input.limits),
         {:ok, context} <- resolve(input, point, collection, edge["event"]),
         {:ok, checked} <- Decision.check(decision, context, input.profile, input.limits),
         true <-
           outcomes?(checked["arbitration"], collection.data["proposals"], List.last(edge["to"])),
         {:ok, hash} <- Validation.hash(checked["arbitration"], input.limits) do
      {:ok,
       %{
         "decision_digest" => checked["decision_digest"],
         "collection_digest" => checked["collection_digest"],
         "arbitration_digest" => hash
       }}
    else
      {:error, _} = error -> error
      _ -> Error.refusal(:parallel_trace_mismatch)
    end
  end

  defp point(program, frame, prior) do
    # Witness binds the current live run in both positions of the prior.
    busy = if prior && prior["status"] == "running", do: prior

    %{
      "format" => "wotex.routines.collection-input@2",
      "time" => frame["time"],
      "membership" => %{
        "generation" => frame["snapshot"]["membership_generation"],
        "programs" => [program["ir_digest"]]
      },
      "entries" => [
        %{
          "program" => program,
          "event" => frame["event"],
          "snapshot" => frame["snapshot"],
          "prior" => %{"original" => prior, "busy" => busy, "edge" => nil}
        }
      ]
    }
  end

  defp retained?(edge, tx, data) do
    [phase, a, b, _] = edge["to"]
    expected = if hd(edge["from"]) == "fresh", do: 2, else: 0

    length(tx["proposals"]) == expected and
      length(tx["run"]["spent"]) == a + b and
      statuses?(phase, a, b, tx["run"], data)
  end

  defp statuses?("cancelled", _, _, run, data) do
    run["status"] == "cancelled" and data["proposals"] == [] and
      data["proposal_states"] == [] and Enum.all?(run["steps"], &(&1["status"] == "cancelled"))
  end

  defp statuses?("live", a, b, run, data) do
    statuses = for charge <- [a, b], do: if(charge == 1, do: "reserved", else: "proposed")

    run["status"] == "running" and
      Enum.map(run["steps"], & &1["status"]) == ["waiting" | statuses] and
      Enum.map(data["proposal_states"], & &1["status"]) == statuses and
      Enum.map(data["proposals"], & &1["path"]) == [[0], [1]]
  end

  defp resolve(input, point, collection, label) do
    change = Map.get(@changes, label)

    dispositions =
      Map.new(collection.data["proposals"], fn proposal ->
        path = proposal["path"]

        rule =
          case change do
            {^path, key, value} -> Map.put(@ordinary, key, value)
            _ -> @ordinary
          end

        {proposal["step_original"], rule}
      end)

    with {:ok, claim} <-
           Arbitration.decide(collection, dispositions, 1, input.profile, input.limits) do
      {:ok,
       %{
         "input" => point,
         "batch_limit" => 1,
         "dispositions" => dispositions,
         "arbitration" => claim
       }}
    end
  end

  defp outcomes?(claim, proposals, choice) do
    decisions =
      Enum.zip_with(proposals, Map.fetch!(@outcomes, choice), fn proposal, outcome ->
        %{"step_original" => proposal["step_original"], "outcome" => outcome}
      end)

    length(decisions) == length(proposals) and claim["decisions"] === decisions and
      claim["selected"] === selected(choice, proposals)
  end

  defp selected(choice, _) when choice in ~w(none clash), do: []
  defp selected("joint", pair), do: [pair]
  defp selected("left-" <> _, [_, right]), do: [[right]]
  defp selected("right-" <> _, [left, _]), do: [[left]]
end
