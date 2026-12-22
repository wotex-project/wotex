defmodule Wotex.Routines.Truth do
  @moduledoc """
  Combines answers that can be true, false or `"unknown"`.

  A condition is `"unknown"` when a value is missing or too old. It then does not count as false:

  | Operation | Result |
  | --- | --- |
  | `all` | False if one is false; else unknown if one is unknown; else true |
  | `any` | True if one is true; else unknown if one is unknown; else false |
  | `negate/1` | Unknown stays unknown |

  A routine starts an Action only if its condition is true.
  """

  alias Wotex.Routines.{Error, Limits, Profile, Validation}

  @type t :: boolean() | String.t()

  @doc "Negates a validated truth; unknown remains unknown."
  @spec negate(term()) :: {:ok, t()} | {:error, Error.t()}
  def negate(true), do: {:ok, false}
  def negate(false), do: {:ok, true}
  def negate("unknown"), do: {:ok, "unknown"}
  def negate(_), do: Error.refusal(:invalid_truth)

  @doc ~S(Combines a list of values with `"all"` or `"any"`. An empty list is an error.)
  @spec combine(term(), term(), Profile.t(), Limits.t()) :: {:ok, t()} | {:error, Error.t()}
  def combine(operation, values, profile, limits) do
    with {:ok, profile} <- Profile.new(profile),
         {:ok, values, _} <- Validation.admit(values, limits, nil),
         :ok <- Validation.choice(operation, ~w(all any), "/op"),
         :ok <- count(values, profile.data["predicate_nodes"]),
         :ok <- Validation.each(values, &Validation.choice(&1, [true, false, "unknown"], "/args")) do
      {:ok, fold(operation, values)}
    end
  end

  # For values that a compiled condition produced. They are truths, and the
  # length of the program already limits how many there are.
  @doc false
  @spec fold(String.t(), [t(), ...]) :: t()
  def fold("all", values) do
    cond do
      false in values -> false
      "unknown" in values -> "unknown"
      true -> true
    end
  end

  def fold("any", values) do
    cond do
      true in values -> true
      "unknown" in values -> "unknown"
      true -> false
    end
  end

  defp count(values, maximum) when is_list(values) and values != [] and length(values) <= maximum,
    do: :ok

  defp count(_, _), do: Error.refusal(:predicate_bound, "/args")
end
