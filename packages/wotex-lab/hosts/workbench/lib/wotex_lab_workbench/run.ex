defmodule WotexLabWorkbench.Run do
  @moduledoc """
  One run of an experiment, successful or not.

  It has a summary, the shape and units of the tensors, the series, the checks, the evidence, and the
  proposed Action with its result.

  A run never permits anything. The rules of the room decide when the Action is about to happen.
  `review_id` finds the same decision again after the browser reconnects. It gives no permission.
  """

  @type status :: :completed | :failed | :awaiting_approval | :dispatched | :cancelled

  @type t :: %__MODULE__{
          id: String.t(),
          experiment: String.t(),
          attempt: pos_integer(),
          params: keyword(),
          status: status(),
          source_mode: String.t(),
          backend: String.t(),
          started_at: DateTime.t(),
          duration_ms: non_neg_integer(),
          summary: [{String.t(), String.t()}],
          tensor: map() | nil,
          timeseries: [map()],
          assertions: [%{id: String.t(), status: atom(), note: String.t()}],
          cleanup: %{status: :ok | :failed, details: map()},
          proposal: map() | nil,
          decision: map() | nil,
          basis: map() | nil,
          review_id: String.t() | nil,
          dispatch: [String.t() | map()] | nil,
          effect: term(),
          record: Wotex.Lab.Evidence.Record.t() | nil,
          record_digest: String.t() | nil,
          error: map() | nil
        }

  @enforce_keys [:id, :experiment, :attempt, :params, :status, :source_mode, :backend, :started_at]
  defstruct [
    :id,
    :experiment,
    :attempt,
    :params,
    :status,
    :source_mode,
    :backend,
    :started_at,
    duration_ms: 0,
    summary: [],
    tensor: nil,
    timeseries: [],
    assertions: [],
    cleanup: %{status: :ok, details: %{}},
    proposal: nil,
    decision: nil,
    basis: nil,
    review_id: nil,
    dispatch: nil,
    effect: nil,
    record: nil,
    record_digest: nil,
    error: nil
  ]

  @doc "The plain-text state shown in the context line and badges."
  @spec state_text(t()) :: String.t()
  def state_text(%__MODULE__{status: :completed}), do: "completed"
  def state_text(%__MODULE__{status: :failed}), do: "failed"
  def state_text(%__MODULE__{status: :awaiting_approval}), do: "awaiting approval"
  def state_text(%__MODULE__{status: :dispatched}), do: "dispatched"
  def state_text(%__MODULE__{status: :cancelled}), do: "cancelled"
end
