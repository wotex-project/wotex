defmodule WotexLabWorkbench.Control.Ledger do
  @moduledoc """
  Remembers which HTTP requests a room has already done.

  An `Idempotency-Key` belongs to one request. `check/3` says whether a request is new, the same as
  before, or a different request with an old key, which is an error. `retain/4` keeps the result.

  A key is never forgotten while the room exists. When `capacity/0` keys are used, every new key is
  refused. Forgetting an old one could run its request twice.

  For a success, only the ID of the run is kept. A repeated request therefore returns the current
  state of the run.
  """

  alias Wotex.Lab.Error

  @capacity 64

  @typedoc "A retained command outcome: a run identifier or the room's refusal."
  @type outcome :: {:ok, String.t()} | {:error, Error.t()}

  @typedoc "Identities keyed by idempotency key."
  @type t :: %{optional(String.t()) => {binary(), outcome()}}

  @doc "The maximum number of identities one room retains."
  @spec capacity() :: pos_integer()
  def capacity, do: @capacity

  @doc "An empty ledger."
  @spec new() :: t()
  def new, do: %{}

  @doc "Classifies a dequeued mutation by its key and fingerprint."
  @spec check(t(), String.t(), binary()) :: :new | {:replay, outcome()} | {:error, Error.t()}
  def check(ledger, key, fingerprint) when is_map(ledger) do
    case Map.fetch(ledger, key) do
      {:ok, {^fingerprint, outcome}} ->
        {:replay, outcome}

      {:ok, {_, _}} ->
        {:error,
         Error.new(
           :idempotency_key_reused,
           :control_api,
           "idempotency key was used for a different request"
         )}

      :error when map_size(ledger) >= @capacity ->
        {:error,
         Error.new(:idempotency_capacity, :control_api, "room retains no more mutation keys")}

      :error ->
        :new
    end
  end

  @doc "Retains the outcome of a command executed under a new key."
  @spec retain(t(), String.t(), binary(), outcome()) :: t()
  def retain(ledger, key, fingerprint, {:ok, run_id} = outcome)
      when is_map(ledger) and is_binary(run_id),
      do: Map.put(ledger, key, {fingerprint, outcome})

  def retain(ledger, key, fingerprint, {:error, %Error{}} = outcome) when is_map(ledger),
    do: Map.put(ledger, key, {fingerprint, outcome})
end
