defmodule Wotex.Routines.Decision do
  @moduledoc """
  Checks a decision again just before you act on it, without calculating everything anew.

  Some time passes between a decision and its Actions. A decision knows how long it stays
  valid: until the next moment at which any timer, deadline or age limit of any routine
  could change the result. `check/4` tests whether that moment has passed.

  ## Use

      :ok = Wotex.Routines.Decision.verify_point(point_input, collection, profile, limits)
      {:ok, decision} = Wotex.Routines.Decision.new(collection, profile, limits)

      current = %{
        "input" => current_input,
        "dispositions" => dispositions,
        "batch_limit" => batch_limit,
        "arbitration" => arbitration
      }

      {:ok, checked} = Wotex.Routines.Decision.check(decision, current, profile, limits)

  | Function | Does |
  | --- | --- |
  | `verify_point/4` | Checks a collection against the input that you saved separately |
  | `new/3` | Creates a decision and calculates how long it is valid |
  | `check/4` | Checks that nothing changed and that it is still valid |
  | `to_map/3` | Checks a decision and returns it as a map |

  Read `current_input` from your storage again. If you reuse the input inside the decision,
  you compare it with itself.

  ## Errors

  | Code | Cause |
  | --- | --- |
  | `:stale_decision_input` | Something other than the time changed |
  | `:stale_decision_time` | The time is outside the valid period, or the clock was replaced |
  | `:stale_decision_arbitration` | The choice of Actions does not follow from the input |
  | `:unsupported_decision_scope` | The collection has the first format; use the second |

  After any of these, calculate a new decision. All parts must fit in the limits, and the
  profile and limits must be the ones in the collection.

  ## What success means

  The result has the scope `"provided_membership_time_cell_only"`: the decision is right for
  the routines that you supplied, at this time. It cannot know about a routine that you
  left out or a run that you did not mention. Check permission and save the reservation in
  one transaction before you act.

  An old collection can still pass `verify_point/4`. That says that it was right then, not
  that you may act on it now.
  """

  alias Wotex.Routines.{
    DecisionArbitration,
    DecisionCell,
    DecisionCollection,
    Error,
    Limits,
    Profile,
    Time,
    Validation
  }

  @enforce_keys [:data]
  defstruct [:data]
  @type t :: %__MODULE__{data: map()}

  @doc "Checks the full claimed collection against independently supplied point input."
  @spec verify_point(term(), term(), Profile.t(), Limits.t()) :: :ok | {:error, Error.t()}
  def verify_point(input, claimed, profile, limits) do
    with {:ok, profile} <- Profile.new(profile),
         {:ok, limits} <- Limits.new(limits),
         {:ok, collection} <- DecisionCollection.admit(claimed, limits),
         :ok <- envelope(%{"input" => input, "collection" => collection}, profile, limits) do
      DecisionCollection.verify(input, collection, profile, limits)
    end
  end

  @doc "Independently verifies a complete Collection@2 and derives its canonical time cell."
  @spec new(term(), Profile.t(), Limits.t()) :: {:ok, t()} | {:error, Error.t()}
  def new(claimed, profile, limits) do
    with {:ok, profile} <- Profile.new(profile),
         {:ok, limits} <- Limits.new(limits),
         {:ok, collection} <- DecisionCollection.admit(claimed, limits),
         :ok <- envelope(%{"collection" => collection}, profile, limits),
         :ok <- DecisionCollection.verify(collection["input"], collection, profile, limits),
         {:ok, cell} <- DecisionCell.derive(collection, limits) do
      body = %{"format" => "wotex.routines.decision@1", "collection" => collection, "cell" => cell}

      with {:ok, digest} <- Validation.hash(body, limits),
           data = Map.put(body, "decision_digest", digest),
           :ok <- Validation.bounded(data, limits) do
        {:ok, %__MODULE__{data: data}}
      end
    end
  end

  @doc "Rechecks the complete point, canonical cell and digest before returning plain data."
  @spec to_map(term(), Profile.t(), Limits.t()) :: {:ok, map()} | {:error, Error.t()}
  def to_map(value, profile, limits) do
    with {:ok, profile} <- Profile.new(profile),
         {:ok, limits} <- Limits.new(limits),
         {:ok, data} <- admit(value, limits),
         :ok <- envelope(%{"decision" => data}, profile, limits),
         :ok <- canonical(data, profile, limits) do
      {:ok, data}
    end
  end

  @doc "Checks actual current input/time and complete arbitration without changing point data."
  @spec check(term(), term(), Profile.t(), Limits.t()) :: {:ok, map()} | {:error, Error.t()}
  def check(value, current, profile, limits) do
    with {:ok, profile} <- Profile.new(profile),
         {:ok, limits} <- Limits.new(limits),
         {:ok, data} <- admit(value, limits),
         {:ok, context, _} <- Validation.admit(current, limits, nil),
         :ok <- Validation.fields(context, ~w(input dispositions batch_limit arbitration)),
         :ok <- Validation.fields(context["input"], ~w(format membership entries time)),
         :ok <- envelope(%{"decision" => data, "context" => context}, profile, limits),
         :ok <- canonical(data, profile, limits),
         :ok <- current_input(data["collection"]["input"], context["input"]),
         {:ok, time} <- Time.to_map(context["input"]["time"], limits),
         :ok <- DecisionCell.check(data["cell"], time),
         :ok <- DecisionArbitration.verify(data["collection"], context, profile, limits) do
      checked(data, context, time, limits)
    end
  end

  defp admit(value, limits) do
    with {:ok, data, _} <- Validation.admit(value, limits, __MODULE__),
         :ok <- Validation.fields(data, ~w(format collection cell decision_digest)),
         :ok <- format(data["format"]) do
      {:ok, data}
    end
  end

  defp format("wotex.routines.decision@1"), do: :ok
  defp format(_), do: Error.refusal(:unsupported_decision_scope, "/format")

  defp envelope(body, profile, limits),
    do:
      Validation.bounded(
        Map.merge(body, %{"profile" => profile.data, "json_limits" => limits.data}),
        limits
      )

  defp canonical(data, profile, limits) do
    with {:ok, collection} <- DecisionCollection.admit(data["collection"], limits),
         :ok <- DecisionCollection.verify(collection["input"], collection, profile, limits),
         {:ok, cell} <- DecisionCell.derive(collection, limits),
         :ok <- equal(data["cell"], cell, "/cell"),
         {:ok, digest} <- Validation.hash(Map.delete(data, "decision_digest"), limits) do
      equal(data["decision_digest"], digest, "/decision_digest")
    end
  end

  defp current_input(point, current) do
    if Map.delete(point, "time") === Map.delete(current, "time"),
      do: :ok,
      else: Error.refusal(:stale_decision_input, "/input")
  end

  defp checked(data, context, time, limits) do
    collection = data["collection"]

    result = %{
      "format" => "wotex.routines.checked-decision@1",
      "scope" => "provided_membership_time_cell_only",
      "decision_digest" => data["decision_digest"],
      "collection_digest" => collection["collection_digest"],
      "point_time" => collection["input"]["time"],
      "checked_time" => time,
      "transitions" => collection["transitions"],
      "proposal_states" => collection["proposal_states"],
      "arbitration" => context["arbitration"]
    }

    with :ok <- Validation.bounded(result, limits), do: {:ok, result}
  end

  defp equal(value, value, _), do: :ok
  defp equal(_, _, path), do: Error.refusal(:invalid_collection_decision, path)
end
