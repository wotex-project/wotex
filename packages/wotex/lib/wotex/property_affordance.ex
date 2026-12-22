defmodule Wotex.PropertyAffordance do
  @moduledoc """
  A Property in a Thing Description: a value that you can read, write or observe.

  | Function | Returns |
  | --- | --- |
  | `new/2`, `to_map/1` | Convert from and to a map |
  | `read_only?/1`, `write_only?/1`, `observable?/1` | What the description says. The device can differ |
  | `forms/1` | The Forms, in the same order |
  | `operations/2` | What you can do with one of these Forms |

  It describes the Property and does not have its value. Use `wotex_runtime` to read it.

  ## Examples

      iex> {:ok, property} = Wotex.PropertyAffordance.new(%{"type" => "number", "readOnly" => true, "forms" => [%{"href" => "/temperature"}]})
      iex> {Wotex.PropertyAffordance.read_only?(property), Wotex.PropertyAffordance.observable?(property)}
      {true, false}
  """

  alias Wotex.{Form, Value}

  @type t :: %__MODULE__{value: map()}
  @enforce_keys [:value]
  defstruct [:value]

  @doc "Builds a Property Affordance value from a JSON-compatible map."
  @spec new(map(), keyword()) :: {:ok, t()} | {:error, Wotex.Error.t()}
  def new(map, opts \\ []), do: Value.build(__MODULE__, map, [], :property_affordance, opts)

  @doc "Returns the complete preserved Property Affordance map."
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = affordance), do: Value.to_map(affordance)

  @doc "Returns whether the affordance declares `readOnly: true`."
  @spec read_only?(t()) :: boolean()
  def read_only?(%__MODULE__{value: value}), do: Map.get(value, "readOnly") == true

  @doc "Returns whether the affordance declares `writeOnly: true`."
  @spec write_only?(t()) :: boolean()
  def write_only?(%__MODULE__{value: value}), do: Map.get(value, "writeOnly") == true

  @doc "Returns whether the affordance declares `observable: true`."
  @spec observable?(t()) :: boolean()
  def observable?(%__MODULE__{value: value}), do: Map.get(value, "observable") == true

  @doc "Returns the affordance Forms validated in the Property interaction context."
  @spec forms(t()) :: {:ok, [Form.t()]} | {:error, Wotex.Error.t()}
  def forms(%__MODULE__{value: value}), do: Value.forms(value, :property)

  @doc "Returns the effective operations of one Form, applying TD 1.1 Property defaults."
  @spec operations(t(), Form.t()) :: [String.t()]
  def operations(%__MODULE__{} = affordance, %Form{} = form) do
    Form.operations(form,
      for: :property,
      read_only: read_only?(affordance),
      write_only: write_only?(affordance)
    )
  end
end
