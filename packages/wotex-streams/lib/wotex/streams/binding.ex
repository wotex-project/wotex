defmodule Wotex.Streams.Binding do
  @moduledoc """
  Connects a stream session to a source, such as a camera or player.

  Implement this for a source that this package does not support yet.

  Each callback runs in a short-lived process. Do not open something there that a later call needs; keep it
  in a process of your own. The context has the pid of the session, so that your process can monitor it.

  When a session closes, stop only what belongs to that session. If a call does not end in time, the session
  does not call your close function and reports that it is not sure. Then keep the source locked until you
  have checked it.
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
  @doc "Returns how much was delivered and what the other side still has."
  @callback status(term(), context()) :: {:ok, map()} | failure()
  @doc "Releases local resources and returns the correlated close result."
  @callback close(term(), context()) :: {:ok, map()} | failure()
end
