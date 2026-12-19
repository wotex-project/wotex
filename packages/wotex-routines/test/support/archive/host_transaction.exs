defmodule ArchiveHost.Transaction do
  @moduledoc false

  @behaviour Wotex.Routines.DriverHost

  alias ArchiveHost.Store
  alias DecisionArchiveInputs, as: Input
  alias Wotex.Routines.Decision

  @impl Wotex.Routines.DriverHost
  def wakeup({id, actor, receiver, opts}, cause, %{work_timeout_ms: budget}) do
    send(receiver, {:wakeup, id, cause, budget})

    result =
      with :held <- advance(id, :reserve, actor, receiver, opts),
           :claimed <- advance(id, :claim, actor, receiver, opts) do
        advance(id, :handoff, actor, receiver, opts)
      end

    send(receiver, {:processed, id, result})
    if result in [:stale, :rolled_back], do: {:error, result}, else: :ok
  end

  # No effect or actor callback runs inside a transaction. The exact four
  # rows used by the calculation must still match under the write lock.
  @spec advance(term(), atom(), term(), pid(), keyword()) :: atom()
  def advance(id, stage, actor, receiver, opts \\ []) do
    cut = Store.read(id)

    case proposal(cut, stage, actor) do
      {:write, next} ->
        checkpoint(opts, stage, :prepared)

        case Store.compare(id, cut, next, Keyword.get(opts, :abort, :none)) do
          :ok ->
            checkpoint(opts, stage, :committed)

            if stage == :handoff and next.work.status == :marked do
              send(receiver, {:simulated_send, id, actor, next.work.step})
              checkpoint(opts, stage, :sent)
            end

            next.work.status

          refusal ->
            refusal
        end

      other ->
        other
    end
  end

  defp checkpoint(opts, stage, point) do
    if hook = opts[:hook], do: hook.(stage, point)
  end

  defp proposal(%{work: %{status: status}}, :reserve, _) when status != :waiting, do: :recovered
  defp proposal(cut, :reserve, _), do: eligible(cut, :reserve, nil)
  defp proposal(%{work: %{status: :held}} = cut, :claim, actor), do: eligible(cut, :claim, actor)

  defp proposal(%{work: %{status: :claimed, actor: actor}} = cut, :handoff, actor),
    do: eligible(cut, :handoff, actor)

  defp proposal(%{work: %{status: :marked, actor: actor}} = cut, stage, actor)
       when stage in [:settle, :unknown] do
    matched = stage == :settle
    status = if matched, do: :settled, else: :unknown

    result = %{
      "kind" => "result",
      "ref" => "receipt:result",
      "path" => cut.work.path,
      "stage" => if(matched, do: "reported_match", else: "protocol_response"),
      "outcome" => if(matched, do: "accepted", else: "unknown"),
      "report_contract" => if(matched, do: cut.work.contract)
    }

    recorded = record(cut, result)
    {:write, %{recorded | work: %{cut.work | status: status}}}
  end

  defp proposal(_, _, _), do: :out_of_order

  defp eligible(cut, stage, actor) do
    case admission(cut) do
      :ok -> evaluate(cut, stage, actor)
      refusal -> terminal(cut, refusal)
    end
  end

  defp admission(%{owner: owner, charges: charges, work: work}) do
    time = owner.input["time"]

    cond do
      owner.cancelled or not owner.active -> :cancelled
      work != nil and work.basis_revision != owner.basis_revision -> :cancelled
      owner.installed !== owner.approved or not current?(owner) -> :blocked
      owner.capacity < 1 or owner.root_limit < max(1, map_size(charges)) -> :blocked
      not in_window?(owner, time) -> :missed
      true -> :ok
    end
  end

  defp current?(owner) do
    [entry] = owner.input["entries"]
    approved = owner.approved
    snapshot = entry["snapshot"]

    owner.input["membership"] === approved.membership and
      entry["program"]["ir_digest"] === approved.program and
      entry["event"]["original"] === owner.original and
      snapshot["resource_revisions"] === approved.resources and
      snapshot["facts"] === approved.facts and
      snapshot["binding_bases"] === approved.bindings and
      owner.profile.data === approved.profile and
      Map.take(owner.input["time"], Map.keys(approved.clock)) === approved.clock
  end

  defp in_window?(owner, time) do
    low = time["utc_low_ms"]
    high = time["utc_high_ms"]
    is_integer(low) and is_integer(high) and owner.due <= low and low <= high and high < owner.until
  end

  defp evaluate(cut, stage, actor) do
    owner = cut.owner
    collection = Input.collection(owner, owner.input)
    decision = Input.decision(owner, collection)
    disposition = %{"constraint" => owner.constraint, "override" => owner.override}
    choices = Map.new(collection.data["proposals"], &{&1["step_original"], disposition})
    current = %{Input.current(owner, collection, 1, choices) | "input" => owner.input}
    {:ok, checked} = Decision.check(decision, current, owner.profile, owner.limits)

    case {checked["arbitration"]["selected"], checked["proposal_states"]} do
      {[[proposal]], [%{"step_original" => step, "status" => state}]} ->
        true = step === proposal["step_original"]
        true = owner.original === proposal["original"]
        move(cut, collection, {stage, state}, proposal, actor)

      {[], []} when stage == :reserve ->
        wait_or_expire(cut, collection)

      _ ->
        terminal(cut, :blocked)
    end
  end

  defp move(%{charges: charges} = cut, collection, {:reserve, "proposed"}, proposal, _)
       when map_size(charges) == 0 do
    step = proposal["step_original"]

    work = %{
      original: cut.owner.original,
      basis_revision: cut.owner.basis_revision,
      step: step,
      path: proposal["path"],
      contract: proposal["evidence_contract"],
      status: :held,
      actor: nil
    }

    receipt = %{
      "kind" => "admission",
      "ref" => "charge:one",
      "path" => work.path,
      "outcome" => "held"
    }

    held = record(retain(cut, collection), receipt)
    [%{"original" => ^step, "ref" => "charge:one"}] = run(held)["spent"]
    {:write, %{held | work: work, charges: %{step => receipt["ref"]}}}
  end

  defp move(cut, collection, {stage, "reserved"}, proposal, actor)
       when stage in [:claim, :handoff] do
    step = cut.work.step
    true = step === proposal["step_original"]
    %{^step => "charge:one"} = cut.charges
    next = retain(cut, collection)

    case stage do
      :claim ->
        {:write, %{next | work: %{cut.work | status: :claimed, actor: actor}}}

      :handoff ->
        marker = %{"kind" => "handoff", "ref" => "handoff:one", "path" => cut.work.path}
        marked = record(next, marker)
        {:write, %{marked | work: %{cut.work | status: :marked}}}
    end
  end

  defp move(cut, _, _, _, _), do: terminal(cut, :blocked)

  defp terminal(%{work: nil} = cut, :missed) do
    work = %{original: cut.owner.original, status: :missed, through: 1}
    {:write, compact(%{cut | work: work})}
  end

  defp terminal(%{work: nil} = cut, status),
    do: {:write, %{cut | work: %{original: cut.owner.original, status: status}}}

  defp terminal(cut, _), do: {:write, %{cut | work: %{cut.work | status: :cancelled}}}

  # For this fixed-period scalar schedule, fold every definitely expired
  # window into a single inclusive range. Never enumerate or queue that gap.
  @spec compact_missed(term()) :: :ok | :stale | :refused
  def compact_missed(id) do
    cut = Store.read(id)

    if match?(%{status: :missed}, cut.work) and current?(cut.owner),
      do: Store.compare(id, cut, compact(cut)),
      else: :refused
  end

  defp compact(%{owner: owner, work: work} = cut) do
    low = owner.input["time"]["utc_low_ms"]

    expired =
      if is_integer(low), do: 1 + Integer.floor_div(low - owner.until, owner.period), else: 0

    %{cut | work: %{work | through: max(work.through, expired)}}
  end

  defp wait_or_expire(cut, collection) do
    result = hd(collection.data["transitions"])["result"]

    if result["outcome"] == "running" do
      next = retain(cut, collection)

      work = %{
        original: cut.owner.original,
        status: :waiting,
        basis_revision: cut.owner.basis_revision
      }

      {:write, %{next | work: work}}
    else
      terminal(cut, :missed)
    end
  end

  defp record(cut, receipt) do
    input = update_in(cut.owner.input, ["entries", Access.at(0), "event"], &Map.merge(&1, receipt))
    collection = Input.collection(cut.owner, input)
    :ok = Decision.verify_point(input, collection, cut.owner.profile, cut.owner.limits)
    next = retain(cut, collection)
    %{next | receipts: [receipt | cut.receipts]}
  end

  defp retain(cut, collection) do
    input = Input.retained(collection)
    %{cut | owner: %{cut.owner | input: input}}
  end

  @spec run(map()) :: map()
  def run(cut), do: hd(cut.owner.input["entries"])["prior"]["original"]

  # A point that was already evaluated while eligible may be retained after
  # its cell expires. Only an uncharged waiting Run can cross this seam.
  @spec retain_delay(term(), map(), map()) :: atom()
  def retain_delay(id, original, collection) do
    cut = Store.read(id)
    point = original.owner
    now = cut.owner.input["time"]
    other = put_in(cut.owner, [:input, "time"], point.input["time"])
    unchanged = %{other | revision: point.revision} === point

    with true <- unchanged and cut.work == nil and cut.charges == %{},
         true <- point.input["time"] === cut.owner.issued_time,
         true <- now["elapsed_ms"] >= point.input["time"]["elapsed_ms"],
         :ok <- admission(cut),
         :ok <- Decision.verify_point(point.input, collection, point.profile, point.limits),
         [] <- collection.data["proposals"],
         {:write, %{work: %{status: :waiting}} = retained} <- wait_or_expire(cut, collection),
         [] <- run(retained)["spent"] do
      retained = put_in(retained.owner.input["time"], now)
      Store.compare(id, cut, retained)
    else
      _ -> :refused
    end
  end
end
