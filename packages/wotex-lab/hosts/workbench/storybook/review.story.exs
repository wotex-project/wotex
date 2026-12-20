defmodule WotexLabWorkbench.Stories.Review do
  @moduledoc "Inert Action review states shared with the static catalogue."

  use PhoenixStorybook.Story, :live_component

  alias PhoenixStorybook.Stories.Variation

  @doc "Returns the catalogue LiveComponent."
  @spec component() :: module()
  def component, do: WotexLabWorkbenchWeb.Storybook.ReviewLive

  @doc "Keeps all states in view for direct comparison."
  @spec variations() :: [Variation.t()]
  def variations do
    [%Variation{id: :states, description: "Local examples with no room commands", attributes: %{}}]
  end
end
