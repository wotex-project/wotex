defmodule WotexContinuum.Requirement do
  @moduledoc false

  # Reads version requirements as `Version` does, but without its warnings. `Version` prints
  # one with a stack trace for each `!=` and `!`. Both are valid here, and the text comes from
  # other systems, which must not be able to fill the log.

  @negations ["!=", "!"]

  @doc false
  @spec valid?(String.t()) :: boolean()
  def valid?(requirement), do: Version.parse_requirement(without_negation(requirement)) != :error

  @doc false
  @spec match?(Version.t(), String.t()) :: boolean()
  def match?(version, requirement) do
    if String.contains?(requirement, "!"),
      do: any_alternative?(version, requirement),
      else: Version.match?(version, requirement)
  end

  # `and` binds tighter than `or`, and there are no parentheses.
  defp any_alternative?(version, requirement) do
    alternatives = String.split(requirement, " or ")
    Enum.any?(alternatives, &all_hold?(version, String.split(&1, " and ")))
  end

  defp all_hold?(version, comparisons), do: Enum.all?(comparisons, &holds?(version, &1))

  defp holds?(version, comparison) do
    equal_or_other = Version.match?(version, without_negation(comparison))
    if String.contains?(comparison, "!"), do: not equal_or_other, else: equal_or_other
  end

  defp without_negation(text), do: String.replace(text, @negations, "==")
end
