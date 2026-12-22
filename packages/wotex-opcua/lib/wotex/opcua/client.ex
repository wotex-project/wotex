defmodule Wotex.OPCUA.Client do
  @moduledoc """
  Connects this package to an OPC UA implementation.

  `Wotex.OPCUA.Open62541` is the one in this package. Implement this for another one, or for your tests.

  Finish within the time that you get. Return a `Wotex.OPCUA.Error` without passwords or long texts from the server. Do not
  connect again or repeat a write or call yourself: the first one may have worked.
  """

  @doc "Opens a connection. If that fails, return an error and never a simulated connection."
  @callback connect(keyword()) :: {:ok, term()} | {:error, term()}

  @doc "Executes a validated operation within a finite timeout, preserving protocol errors."
  @callback request(term(), map(), pos_integer()) :: {:ok, term()} | {:error, term()}

  @doc "Releases only resources owned by this handle; must be idempotent."
  @callback disconnect(term()) :: :ok | {:error, term()}

  @doc """
  Sends the changes of a value to a process, until you stop it.

  This callback is optional.
  """
  @callback subscribe(term(), map(), pid(), pos_integer()) ::
              {:ok, Wotex.OPCUA.Subscription.t()} | {:error, term()}

  @doc "Stops a subscription. Stopping it twice returns `:ok`."
  @callback unsubscribe(term(), Wotex.OPCUA.Subscription.t(), pos_integer()) ::
              :ok | {:error, term()}

  @optional_callbacks subscribe: 4, unsubscribe: 3
end
