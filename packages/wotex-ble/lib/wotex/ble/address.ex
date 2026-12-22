defmodule Wotex.BLE.Address do
  @moduledoc """
  Says which characteristic to read or write.

  | Field | Meaning |
  | --- | --- |
  | `service`, `characteristic` | UUIDs, short or long. Required |
  | `handle` | The number of the characteristic, if a device has the same UUID twice |
  | `object_path`, `generation` | Filled in when you discover a device with BlueZ |
  | `native_route` | Filled in when you discover a device with CoreBluetooth |

  `new/1` takes a map and `from_topic/1` a text with two UUIDs and a slash between them. Use an address that you discovered
  only with the same connection. A value has at most 512 bytes.

  ## Examples

      iex> {:ok, address} = Wotex.BLE.Address.new(%{service: 0x180F, characteristic: 0x2A19, handle: 37})
      iex> {address.service, address.characteristic, address.handle}
      {"0000180f-0000-1000-8000-00805f9b34fb", "00002a19-0000-1000-8000-00805f9b34fb", 37}
  """
  alias Wotex.BLE.{Error, ObjectPath, UUID}
  @enforce_keys [:service, :characteristic]
  defstruct [:service, :characteristic, :handle, :object_path, :generation, :native_route]

  @type t :: %__MODULE__{
          service: String.t(),
          characteristic: String.t(),
          handle: 1..65_535 | nil,
          object_path: String.t() | nil,
          generation: 0..0xFFFF_FFFF_FFFF_FFFF | nil,
          native_route: {:core_bluetooth, 1..256} | nil
        }

  @doc "Validates UUID identities and optional ATT handle without discovering hardware."
  @spec new(term()) :: {:ok, t()} | {:error, Error.t()}
  def new(%{service: service, characteristic: characteristic} = map) do
    with {:ok, service} <- UUID.normalize(service),
         {:ok, characteristic} <- UUID.normalize(characteristic),
         :ok <- validate_selection(map) do
      {:ok,
       %__MODULE__{
         service: service,
         characteristic: characteristic,
         handle: Map.get(map, :handle),
         object_path: Map.get(map, :object_path),
         generation: Map.get(map, :generation),
         native_route: Map.get(map, :native_route)
       }}
    end
  end

  def new(_), do: {:error, Error.new(:invalid_address)}

  @doc false
  @spec fields(t()) :: map()
  def fields(%__MODULE__{native_route: nil} = address) do
    address
    |> Map.from_struct()
    |> Map.delete(:native_route)
  end

  def fields(%__MODULE__{} = address), do: Map.from_struct(address)

  @doc "Parses exactly two UUIDs separated by one slash without default identities."
  @spec from_topic(term()) :: {:ok, t()} | {:error, Error.t()}
  def from_topic(topic) when is_binary(topic) and byte_size(topic) <= 73 do
    with [service, characteristic] <- String.split(topic, "/", parts: 3),
         {:ok, address} <- new(%{service: service, characteristic: characteristic}) do
      {:ok, address}
    else
      _ -> {:error, Error.new(:invalid_address)}
    end
  end

  def from_topic(_), do: {:error, Error.new(:invalid_address)}

  @doc "Validates a GATT request and the 512-byte attribute value limit."
  @spec validate_message(term()) :: :ok | {:error, Error.t()}
  def validate_message(%{type: type} = message) when type in [:read, :write] do
    with {:ok, _} <- new(message) do
      value = Map.get(message, :value)

      cond do
        type == :read and Map.has_key?(message, :write_mode) ->
          {:error, Error.new(:invalid_options)}

        type == :write and
            Map.get(message, :write_mode, :with_response) not in [:with_response, :without_response] ->
          {:error, Error.new(:invalid_options)}

        type == :write and (not is_binary(value) or byte_size(value) > 512) ->
          {:error, Error.new(:invalid_value)}

        true ->
          :ok
      end
    end
  end

  def validate_message(_), do: {:error, Error.new(:invalid_message)}

  defp validate_selection(map) do
    handle = Map.get(map, :handle)
    path = Map.get(map, :object_path)
    generation = Map.get(map, :generation)
    route = Map.get(map, :native_route)

    cond do
      not (is_nil(handle) or (is_integer(handle) and handle in 1..65_535)) ->
        {:error, Error.new(:invalid_handle)}

      not (is_nil(path) or ObjectPath.valid?(path)) ->
        {:error, Error.new(:invalid_object_path, :object_path)}

      not (is_nil(generation) or
               (is_integer(generation) and generation in 0..0xFFFF_FFFF_FFFF_FFFF)) ->
        {:error, Error.new(:invalid_generation, :generation)}

      not valid_native_route?(route, generation, handle, path) ->
        {:error, Error.new(:invalid_address, :native_route)}

      true ->
        :ok
    end
  end

  defp valid_native_route?(nil, _, _, _), do: true

  defp valid_native_route?({:core_bluetooth, token}, generation, nil, nil)
       when is_integer(token) and token in 1..256 and is_integer(generation) and generation > 0,
       do: true

  defp valid_native_route?(_, _, _, _), do: false
end
