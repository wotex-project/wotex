defmodule Wotex.BACnet.Address do
  @moduledoc """
  Says which value to read or write: an object, its number and a Property.

  | Field | Value |
  | --- | --- |
  | `object_type` | A name such as `:analog_input`, or a number |
  | `instance` | The number of the object, from 0 to 4,194,302 |
  | `property` | A name such as `:present_value`, or a number |
  | `array_index` | One item of a list. `0` gives its length |
  | `priority` | For writing, from 1 (highest) to 16 |

  Use numbers for the objects and Properties of a manufacturer. In the result, names are numbers.

  ## Examples

      iex> {:ok, address} = Wotex.BACnet.Address.new(%{object_type: :analog_output, instance: 0, property: :present_value, array_index: 0, priority: 8})
      iex> {address.object_type, address.property, address.array_index, address.priority}
      {1, 85, 0, 8}
  """
  alias Wotex.BACnet.{Error, Value}

  @objects %{
    analog_input: 0,
    analog_output: 1,
    analog_value: 2,
    binary_input: 3,
    binary_output: 4,
    binary_value: 5,
    device: 8,
    file: 10,
    multi_state_input: 13,
    multi_state_output: 14,
    schedule: 17,
    multi_state_value: 19,
    trend_log: 20
  }
  @properties %{
    present_value: 85,
    object_name: 77,
    object_type: 79,
    object_identifier: 75,
    description: 28,
    status_flags: 111,
    event_state: 36,
    reliability: 103,
    units: 117
  }
  @enforce_keys [:object_type, :instance, :property]
  defstruct [:object_type, :instance, :property, :array_index, :priority]

  @type t :: %__MODULE__{
          object_type: 0..1023,
          instance: 0..4_194_302,
          property: 0..4_194_303,
          array_index: non_neg_integer() | nil,
          priority: 1..16 | nil
        }

  @doc "Normalizes standard names or preserves numeric proprietary identifiers."
  @spec new(term()) :: {:ok, t()} | {:error, Error.t()}
  def new(%{object_type: type, instance: instance, property: property} = input) do
    type = Map.get(@objects, type, type)
    property = Map.get(@properties, property, property)
    index = Map.get(input, :array_index)
    priority = Map.get(input, :priority)

    if bounded?(type, 0, 1023) and bounded?(instance, 0, 4_194_302) and
         bounded?(property, 0, 4_194_303) and optional?(index, 0, 4_294_967_295) and
         optional?(priority, 1, 16),
       do:
         {:ok,
          %__MODULE__{
            object_type: type,
            instance: instance,
            property: property,
            array_index: index,
            priority: priority
          }},
       else: {:error, Error.new(:invalid_address)}
  end

  def new(_), do: {:error, Error.new(:invalid_address)}

  @doc "Validates legacy message addressing and requires an explicit write value."
  @spec validate_message(map()) :: :ok | {:error, Error.t()}
  def validate_message(%{type: type} = message) when type in [:read_property, :write_property] do
    with {:ok, address} <- new(message) do
      validate_operation(type, address, message)
    end
  end

  def validate_message(_), do: {:error, Error.new(:invalid_message)}

  defp validate_operation(:read_property, %{priority: nil}, _), do: :ok

  defp validate_operation(:read_property, _, _),
    do: {:error, Error.new(:invalid_priority, :priority)}

  defp validate_operation(:write_property, _, message) do
    case Map.fetch(message, :value) do
      {:ok, value} -> Value.validate_write(value)
      :error -> {:error, Error.new(:missing_value)}
    end
  end

  defp bounded?(value, min, max), do: is_integer(value) and value >= min and value <= max
  defp optional?(nil, _, _), do: true
  defp optional?(value, min, max), do: bounded?(value, min, max)
end
