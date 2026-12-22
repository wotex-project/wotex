defmodule Wotex.BACnet.Client do
  @moduledoc """
  Connects this package to a BACnet stack.

  `Wotex.BACnet.IPv4` and `Wotex.BACnet.BACstack` are included. Implement this for another stack, or for your tests.
  Reading several Properties, finding devices and subscriptions are optional.

  Finish within the time that you get; you are not stopped. Return a `Wotex.BACnet.Error` without passwords or long
  texts from the device. Do not repeat a write yourself: the first one may have worked.
  """

  @doc "Opens a client handle using explicit configuration. No simulator fallback is allowed."
  @callback connect(keyword()) :: {:ok, term()} | {:error, term()}

  @doc "Executes a validated operation within a finite timeout, preserving protocol errors."
  @callback request(term(), map(), pos_integer()) :: {:ok, term()} | {:error, term()}

  @doc "Releases only resources owned by this handle; must be idempotent."
  @callback disconnect(term()) :: :ok | {:error, term()}
  @doc "Establishes a finite typed subscription within the supplied timeout."
  @callback subscribe(term(), Wotex.BACnet.COVRequest.t(), pid(), pos_integer()) ::
              {:ok, Wotex.BACnet.Subscription.t()} | {:error, term()}

  @doc "Cancels the original subscription and releases its owned listener and timers."
  @callback unsubscribe(term(), Wotex.BACnet.Subscription.t(), pos_integer()) ::
              :ok | {:error, term()}

  @doc "Reads an already normalized batch sequentially in one bounded operation slot."
  @callback read_properties(term(), [map()], pos_integer()) :: {:ok, map()} | {:error, term()}

  @doc "Collects a bounded observation window using an explicit configured Who-Is destination."
  @callback who_is(term(), non_neg_integer() | nil, non_neg_integer() | nil, pos_integer()) ::
              {:ok, [Wotex.BACnet.Device.t()]} | {:error, term()}

  @optional_callbacks subscribe: 4, unsubscribe: 3, read_properties: 3, who_is: 4
end
