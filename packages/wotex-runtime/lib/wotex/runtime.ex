defmodule Wotex.Runtime do
  @moduledoc """
  Reads, writes and observes Things through whichever protocol they support.

    * `Wotex.Runtime.ConsumedThing` uses a Thing described by someone else
    * `Wotex.Runtime.ExposedThing` offers a Thing of your own
    * `Wotex.Runtime.Transport` is the behaviour a protocol package implements
    * `Wotex.Runtime.Credentials` is where your application supplies credentials
    * `Wotex.Runtime.Retry` says whether a failure is worth retrying

  Calls run in the calling process. A subscription is a child specification for your
  own supervisor. Runtime keeps no Thing state, decides no permissions and never
  retries by itself.

  `operations/0` and `thing_operations/0` list the operation names, which come from
  Thing Description 1.1. A successful result means that the exchange worked, not that a
  device acted. The README has a complete example.
  """

  @affordance_operations ~w(readproperty writeproperty observeproperty unobserveproperty invokeaction queryaction cancelaction subscribeevent unsubscribeevent)a
  @thing_operations ~w(readallproperties writeallproperties readmultipleproperties writemultipleproperties observeallproperties unobserveallproperties queryallactions subscribeallevents unsubscribeallevents)a
  @operations @affordance_operations ++ @thing_operations

  @type operation ::
          :readproperty
          | :writeproperty
          | :observeproperty
          | :unobserveproperty
          | :invokeaction
          | :queryaction
          | :cancelaction
          | :subscribeevent
          | :unsubscribeevent
          | :readallproperties
          | :writeallproperties
          | :readmultipleproperties
          | :writemultipleproperties
          | :observeallproperties
          | :unobserveallproperties
          | :queryallactions
          | :subscribeallevents
          | :unsubscribeallevents

  @type thing_operation ::
          :readallproperties
          | :writeallproperties
          | :readmultipleproperties
          | :writemultipleproperties
          | :observeallproperties
          | :unobserveallproperties
          | :queryallactions
          | :subscribeallevents
          | :unsubscribeallevents

  @type interaction_type :: :thing | :property | :action | :event

  @doc """
  Returns the complete supported TD 1.1 operation vocabulary as atoms.

  The order is stable and groups Property operations before Action, Event, and
  Thing-level operations. A binding profile declares the subset it implements.
  """
  @spec operations() :: [operation(), ...]
  def operations, do: @operations

  @doc "Lists the operations for a complete Thing in Thing Description 1.1."
  @spec thing_operations() :: [thing_operation(), ...]
  def thing_operations, do: @thing_operations

  @doc "Returns the TD interaction context for an operation, or `nil` when unsupported."
  @spec interaction_type(atom()) :: interaction_type() | nil
  def interaction_type(operation)
      when operation in ~w(readproperty writeproperty observeproperty unobserveproperty)a,
      do: :property

  def interaction_type(operation)
      when operation in ~w(invokeaction queryaction cancelaction)a,
      do: :action

  def interaction_type(operation)
      when operation in ~w(subscribeevent unsubscribeevent)a,
      do: :event

  def interaction_type(operation) when operation in @thing_operations, do: :thing
  def interaction_type(_), do: nil
end
