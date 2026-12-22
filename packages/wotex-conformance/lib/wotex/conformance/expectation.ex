defmodule Wotex.Conformance.Expectation do
  @moduledoc """
  The right answer for a test case.

  The answer must be exactly the same, compared in the form of `Wotex.Conformance.Canonical`. The order
  of keys in the JSON therefore does not matter.

  The tested program never receives this, so it cannot copy the answer.

  ## Examples

      iex> {:ok, expectation} = Wotex.Conformance.Expectation.from_map(%{"operator" => "exact", "value" => %{"accepted" => true}})
      iex> Wotex.Conformance.Expectation.to_map(expectation)
      %{"operator" => "exact", "value" => %{"accepted" => true}}
  """

  alias Wotex.Conformance.{Canonical, Error, Input, Value}

  @enforce_keys [:operator, :value, :digest]
  defstruct [:operator, :value, :digest]

  @type t :: %__MODULE__{operator: :exact, value: Value.json_value(), digest: String.t()}

  @doc "Makes an expectation from a map. The answer must be exactly the same."
  @spec from_map(map()) :: {:ok, t()} | {:error, Error.t()}
  def from_map(input) when is_map(input) do
    with :ok <- Input.only_keys(input, ~w(operator value)),
         {:ok, operator_input} <- Input.required(input, :operator),
         {:ok, operator} <- validate_operator(operator_input),
         {:ok, value} <- Input.required(input, :value),
         {:ok, validated} <- Value.validate(value),
         {:ok, digest} <- Canonical.digest(validated) do
      {:ok, %__MODULE__{operator: operator, value: validated, digest: digest}}
    end
  end

  def from_map(_),
    do: {:error, Error.new(:invalid_type, :vector, "expectation must be an object")}

  @doc "Alias for `from_map/1`, the map-shaped expectation constructor."
  @spec new(map()) :: {:ok, t()} | {:error, Error.t()}
  def new(input), do: from_map(input)

  @doc "Serializes the expectation without exposing its derived digest."
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = expectation) do
    %{
      "operator" => Atom.to_string(expectation.operator),
      "value" => expectation.value
    }
  end

  defp validate_operator("exact"), do: {:ok, :exact}
  defp validate_operator(:exact), do: {:ok, :exact}

  defp validate_operator(_) do
    {:error,
     Error.new(:unsupported_operator, :vector, "expectation operator is not supported",
       path: ["operator"]
     )}
  end
end
