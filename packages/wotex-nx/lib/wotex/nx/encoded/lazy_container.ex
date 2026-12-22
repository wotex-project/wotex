defimpl Nx.LazyContainer, for: Wotex.Nx.Encoded do
  @moduledoc """
  Lets you pass a `Wotex.Nx.Encoded` directly to a compiled Nx function.

  It passes the work on to the `Nx.Batch` inside.
  """

  @impl Nx.LazyContainer
  def traverse(%Wotex.Nx.Encoded{batch: batch}, acc, fun) do
    Nx.LazyContainer.traverse(batch, acc, fun)
  end
end
