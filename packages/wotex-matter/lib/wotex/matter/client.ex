defmodule Wotex.Matter.Client do
  @moduledoc """
  Connects this package to a Matter controller.

  The package has one. Implement this for another controller, or for your tests.

  Finish within the time that you get. Return a `Wotex.Matter.Error` without keys or long texts. Do not repeat a write or command
  yourself: the first one may have worked.
  """

  @doc "Opens a connection. If that fails, return an error and never a simulated connection."
  @callback connect(keyword()) :: {:ok, term()} | {:error, term()}

  @doc "Executes a validated operation within a finite timeout, preserving protocol errors."
  @callback request(term(), map(), pos_integer()) :: {:ok, term()} | {:error, term()}

  @doc "Releases only resources owned by this handle; must be idempotent."
  @callback disconnect(term()) :: :ok | {:error, term()}

  @doc "Establishes a validated subscription for the exact receiver."
  @callback subscribe(term(), map(), pid(), pos_integer()) ::
              {:ok, term()} | {:error, term()}

  @doc "Cancels a subscription owned by this client handle."
  @callback unsubscribe(term(), term(), pos_integer()) :: :ok | {:error, term()}

  @optional_callbacks subscribe: 4, unsubscribe: 3
end
