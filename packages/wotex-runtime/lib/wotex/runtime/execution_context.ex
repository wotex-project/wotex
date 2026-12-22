defmodule Wotex.Runtime.ExecutionContext do
  @moduledoc """
  The context of a request together with its credential.

  A `Wotex.Runtime.Transport` gets this for one call. Use the credential for that call only. Do
  not store it, log it, send it to another process or put it in an error, result or
  subscription handle. Inspecting this value does not show the credential.
  """

  alias Wotex.Runtime.Context

  @derive {Inspect, only: [:context]}
  @type t :: %__MODULE__{context: Context.t(), credential: term()}
  @enforce_keys [:context, :credential]
  defstruct [:context, :credential]

  @doc """
  Pairs a public `Wotex.Runtime.Context` with the credential resolved for one
  immediate transport call.

  Runtime builds this value itself after Form selection and credential
  resolution. The constructor is public so that a `Wotex.Runtime.Transport`
  implementation and its tests can exercise `c:Wotex.Runtime.Transport.request/3`
  and the subscription callbacks directly; `credential` is opaque to Runtime
  and `nil` when no credential applies. Constructing an execution context
  grants no authority beyond the consumer decision that produced the
  credential.
  """
  @spec new(Context.t(), term()) :: t()
  def new(%Context{} = context, credential),
    do: %__MODULE__{context: context, credential: credential}
end
