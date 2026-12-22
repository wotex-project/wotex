defmodule Wotex.Thread.Client do
  @moduledoc """
  Connects this package to something that manages a Thread node.

  `Wotex.Thread.Daemon` and `Wotex.Thread.OpenThread` are included. Implement this for another one, or for
  your tests.

  Finish within the time that you get. Return a `Wotex.Thread.Error`, without network keys or the text that
  the node returned. Do not repeat a change yourself: the first one may have worked.
  """

  @doc "Opens a client handle using explicit configuration. No simulator fallback is allowed."
  @callback connect(keyword()) :: {:ok, term()} | {:error, term()}

  @doc "Executes a validated operation within a finite timeout, preserving protocol errors."
  @callback request(term(), map(), pos_integer()) :: {:ok, term()} | {:error, term()}

  @doc "Releases only resources owned by this handle; must be idempotent."
  @callback disconnect(term()) :: :ok | {:error, term()}
end
