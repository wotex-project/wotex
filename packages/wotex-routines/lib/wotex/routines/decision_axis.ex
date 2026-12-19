defmodule Wotex.Routines.DecisionAxis do
  @moduledoc false

  # A point and its fixed domain followed by the nearest inclusive endpoints.
  # Each update retains the nearest endpoints without keeping the cut history.
  @opaque t :: {integer(), integer(), integer(), integer(), integer()}

  @doc "Starts with the complete inclusive domain around an admitted clock coordinate."
  @spec new(integer(), integer(), integer()) :: t()
  def new(point, minimum, maximum), do: {point, minimum, maximum, minimum, maximum}

  @doc "Narrows one coordinate at an in-domain cut. A missing UTC coordinate stays absent."
  @spec nearest(t() | nil, integer()) :: t() | nil
  def nearest(nil, _), do: nil

  def nearest({point, minimum, maximum, lower, upper} = axis, cut) do
    cond do
      cut < minimum or cut > maximum -> axis
      cut <= point -> {point, minimum, maximum, max(lower, cut), upper}
      true -> {point, minimum, maximum, lower, min(upper, cut - 1)}
    end
  end

  @doc "Projects inclusive endpoints, disallowing motion behind the elapsed point."
  @spec interval(t(), boolean()) :: %{required(String.t()) => integer()}
  def interval({point, _, _, lower, upper}, forward),
    do: %{"min" => if(forward, do: point, else: lower), "max" => upper}
end
