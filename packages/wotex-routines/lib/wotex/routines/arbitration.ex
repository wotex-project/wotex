defmodule Wotex.Routines.Arbitration do
  @moduledoc """
  Decides which Actions go first when routines want different things.

  `decide/5` takes a `Wotex.Routines.Collection`, what you permit, how many Actions you want
  now, the profile and the limits. It works in this order:

  1. Leave out what is not permitted.
  2. Apply the choices of a person. A proposal with the override `"selected"` wins from others
     that need the same resource; one with `"suppressed"` is left out.
  3. Put proposals for the same Action together, so that it is done once.
  4. Find proposals that still need the same resource for different things. None of them is
     chosen.
  5. Choose as many of the rest as you asked for.

  A conflict counts even if one of the Actions would not fit in this batch.

  ## What you permit

  Give each proposal, by its `"step_original"`, a map with two members:

  | Member | Values |
  | --- | --- |
  | `"constraint"` | `"allowed"`, `"refused"` or `"unknown"` |
  | `"override"` | `"none"`, `"selected"` or `"suppressed"` |

  A proposal without this is an error.

  ## Result

  `"selected"` has the groups to do now, each with all proposals that it covers. `"decisions"`
  has the outcome of every proposal:

  | Outcome | Meaning |
  | --- | --- |
  | `"selected"` | Do it |
  | `"coalesced"` | Done together with another one |
  | `"conflict"` | Another routine wants something else |
  | `"constraint-refused"`, `"constraint-unknown"` | Not permitted, or not known |
  | `"override-suppressed"` | A person stopped it or chose another one |
  | `"batch-deferred"` | Later. It stays in the run |

  The batch size counts groups and can be at most `"pending_work"` of the profile.

  Save the collection too; the result has only its digest. A chosen proposal may already be
  reserved by an earlier decision: look in the collection, and do not reserve or send it
  again.

  Being chosen is not permission. Check that and save the reservation in one transaction
  before you send anything.
  """

  alias Wotex.Routines.{Collection, Error, Limits, Profile, Validation}

  @equivalence ~w(installed_basis operation input thing_id resource_roles resource_domains completion evidence_contract)

  @doc """
  Checks the collection again, solves all conflicts and then applies the limit for the batch.
  """
  @spec decide(term(), term(), term(), Profile.t(), Limits.t()) ::
          {:ok, map()} | {:error, Error.t()}
  def decide(collection, dispositions, batch_limit, profile, limits) do
    with {:ok, profile} <- Profile.new(profile),
         {:ok, limits} <- Limits.new(limits),
         {:ok, collection} <- Collection.to_map(collection, profile, limits),
         {:ok, dispositions, _} <- Validation.admit(dispositions, limits, nil),
         :ok <- dispositions(dispositions, collection["proposals"]),
         :ok <- batch(batch_limit, profile, limits) do
      proposals = collection["proposals"]
      {eligible, outcomes} = constraints(proposals, dispositions)
      {eligible, outcomes} = overrides(eligible, dispositions, outcomes)
      groups = groups(eligible)
      domains = index_domains(Enum.map(groups, &elem(&1, 0)))
      {selected, outcomes} = select(groups, domains, batch_limit, outcomes)

      decisions =
        Enum.map(
          proposals,
          &%{"step_original" => &1["step_original"], "outcome" => outcomes[&1["step_original"]]}
        )

      result = %{
        "collection_digest" => collection["collection_digest"],
        "dispositions" => dispositions,
        "batch_limit" => batch_limit,
        "selected" => selected,
        "decisions" => decisions
      }

      with :ok <- Validation.bounded(result, limits), do: {:ok, result}
    end
  end

  defp dispositions(data, proposals) do
    ids = Enum.map(proposals, & &1["step_original"])

    with :ok <- Validation.fields(data, ids) do
      Validation.each(Map.values(data), fn disposition ->
        with :ok <- Validation.fields(disposition, ~w(constraint override)),
             :ok <-
               Validation.choice(
                 disposition["constraint"],
                 ~w(allowed refused unknown),
                 "/constraint"
               ) do
          Validation.choice(disposition["override"], ~w(none selected suppressed), "/override")
        end
      end)
    end
  end

  defp batch(value, profile, limits) do
    with :ok <- Validation.integer(value, limits, "/batch_limit", 1) do
      if value <= profile.data["pending_work"], do: :ok, else: Error.refusal(:batch_bound)
    end
  end

  defp constraints(proposals, dispositions) do
    Enum.reduce(proposals, {[], %{}}, fn proposal, {eligible, outcomes} ->
      id = proposal["step_original"]

      case dispositions[id]["constraint"] do
        "allowed" -> {[{Map.take(proposal, @equivalence), proposal} | eligible], outcomes}
        "refused" -> {eligible, Map.put(outcomes, id, "constraint-refused")}
        "unknown" -> {eligible, Map.put(outcomes, id, "constraint-unknown")}
      end
    end)
    |> ordered()
  end

  defp overrides(proposals, dispositions, outcomes) do
    selected =
      for {key, proposal} <- proposals,
          dispositions[proposal["step_original"]]["override"] == "selected",
          do: key

    domains = index_domains(selected)

    Enum.reduce(proposals, {[], outcomes}, fn {key, proposal} = pair, {eligible, outcomes} ->
      id = proposal["step_original"]

      if suppressed?(dispositions[id]["override"], key, domains),
        do: {eligible, Map.put(outcomes, id, "override-suppressed")},
        else: {[pair | eligible], outcomes}
    end)
    |> ordered()
  end

  defp suppressed?("suppressed", _, _), do: true
  defp suppressed?("selected", _, _), do: false
  defp suppressed?("none", key, domains), do: incompatible?(key, domains)
  defp ordered({proposals, outcomes}), do: {Enum.reverse(proposals), outcomes}

  defp groups(proposals) do
    {order, grouped} =
      Enum.reduce(proposals, {[], %{}}, fn {key, proposal}, {order, grouped} ->
        if Map.has_key?(grouped, key),
          do: {order, Map.update!(grouped, key, &[proposal | &1])},
          else: {[key | order], Map.put(grouped, key, [proposal])}
      end)

    order
    |> Enum.reverse()
    |> Enum.map(&{&1, Enum.reverse(grouped[&1])})
  end

  # A domain has either one exact equivalence key or incompatible claims.
  # Once two distinct keys occur no further claim can resolve that conflict.
  defp index_domains(keys) do
    Enum.reduce(keys, %{}, fn key, domains ->
      Enum.reduce(key["resource_domains"], domains, &claim(&2, &1, key))
    end)
  end

  defp claim(domains, id, key) do
    case domains do
      %{^id => ^key} -> domains
      %{^id => _} -> Map.put(domains, id, :conflict)
      _ -> Map.put(domains, id, key)
    end
  end

  defp incompatible?(key, domains) do
    Enum.any?(key["resource_domains"], &(Map.get(domains, &1, key) !== key))
  end

  defp select(groups, domains, batch_limit, outcomes) do
    {selected, outcomes, _} =
      Enum.reduce(groups, {[], outcomes, 0}, fn {key, group}, {selected, outcomes, count} ->
        cond do
          incompatible?(key, domains) ->
            {selected, mark(group, outcomes, "conflict"), count}

          count >= batch_limit ->
            {selected, mark(group, outcomes, "batch-deferred"), count}

          true ->
            [first | rest] = group
            outcomes = Map.put(outcomes, first["step_original"], "selected")
            outcomes = mark(rest, outcomes, "coalesced")
            {[group | selected], outcomes, count + 1}
        end
      end)

    {Enum.reverse(selected), outcomes}
  end

  defp mark(proposals, outcomes, outcome),
    do: Enum.reduce(proposals, outcomes, &Map.put(&2, &1["step_original"], outcome))
end
