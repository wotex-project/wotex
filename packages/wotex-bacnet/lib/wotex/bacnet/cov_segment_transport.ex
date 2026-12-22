defmodule Wotex.BACnet.COVSegmentTransport do
  @moduledoc """
  Keeps long COV reports apart from other long answers.

  BACstack combines the parts of a message by their source. A report and an answer from the same device could be
  mixed up. `Wotex.BACnet.StackCOV` therefore marks the source of a report, and this module removes the mark when a
  confirmation is sent.
  """

  @doc false
  @spec is_valid_destination(term()) :: boolean()
  # Pinned SDK transport callback spelling.
  # credo:disable-for-next-line Credo.Check.Readability.PredicateFunctionNames
  def is_valid_destination({:cov, module, source}), do: module.is_valid_destination(source)

  @doc false
  @spec send(term(), term(), term(), keyword()) :: term()
  def send(portal, {:cov, module, source}, apdu, options),
    do: module.send(portal, source, apdu, options)
end
