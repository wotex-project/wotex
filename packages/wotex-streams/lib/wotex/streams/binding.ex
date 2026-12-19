defmodule Wotex.Streams.Binding do
  @moduledoc """
  Consumer-installed port for a single explicitly supervised stream session.

  Callbacks run in short-lived workers. The consumer owns durable resources
  and monitors the session pid in the context. A worker cannot own resources
  needed by later calls. Closing releases only the exact local handle.
  The session waits for worker exit between calls. After cancellation the
  wait and local release share the cleanup deadline. If exit cannot be
  confirmed in time the session skips release and reports unconfirmed
  cleanup. The consumer must retain the exclusive grant in that case.
  """
  @type context :: %{
          session: pid(),
          deadline_us: integer(),
          operation: String.t(),
          status: map(),
          original: map() | nil,
          local_only: boolean()
        }
  @type failure :: {:error, Wotex.Streams.error()}

  @doc "Resolves private configuration without starting a source."
  @callback prepare(term(), map(), context()) :: {:ok, term()} | failure()
  @doc "Opens a prepared handle without starting ingress."
  @callback open(term(), map(), context()) :: {:ok, term()} | failure()
  @doc "Accepts a complete binary frame and reports its accepted byte count."
  @callback send_frame(term(), map(), context()) :: {:ok, non_neg_integer()} | failure()
  @doc "Returns an original-correlated result for one admitted transition."
  @callback control(term(), map(), context()) :: {:ok, map()} | failure()
  @doc "Reports current delivery and remote tail evidence."
  @callback status(term(), context()) :: {:ok, map()} | failure()
  @doc "Releases local resources and returns the correlated close result."
  @callback close(term(), context()) :: {:ok, map()} | failure()
end
