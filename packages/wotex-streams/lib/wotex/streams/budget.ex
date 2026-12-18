defmodule Wotex.Streams.Budget do
  @moduledoc false

  # Stop before encoding or sorting. Reject structs before any protocol dispatch.
  @doc false
  @spec fits?(term(), map()) :: boolean()
  def fits?(value, limits) do
    bytes = limits["max_control_bytes"]
    visit(value, limits["max_depth"], {limits["max_nodes"], bytes})
    IO.iodata_length(JSON.encode_to_iodata!(value)) <= bytes
  catch
    :invalid -> false
  end

  # Only walk checked metadata. Its depth and node count are already bounded.
  # Private handles and callbacks stay with their owner.
  @doc false
  @spec detach(term()) :: term()
  def detach(map) when is_map(map), do: Map.new(map, fn {k, v} -> {detach(k), detach(v)} end)
  def detach(list) when is_list(list), do: Enum.map(list, &detach/1)

  def detach(text) when is_binary(text) do
    if :binary.referenced_byte_size(text) > byte_size(text), do: :binary.copy(text), else: text
  end

  def detach(value), do: value

  defp visit(_, 0, _), do: throw(:invalid)
  defp visit(_, _, {0, _}), do: throw(:invalid)
  defp visit(%{__struct__: _}, _, _), do: throw(:invalid)

  defp visit(map, depth, {nodes, bytes}) when is_map(map) and map_size(map) < nodes do
    :maps.fold(
      fn key, value, {n, b} ->
        visit(value, depth - 1, {n, charge(key, b)})
      end,
      {nodes - 1, bytes},
      map
    )
  end

  defp visit(list, depth, {n, b}) when is_list(list), do: items(list, depth - 1, {n - 1, b})
  defp visit(text, _, {n, b}) when is_binary(text), do: {n - 1, charge(text, b)}
  defp visit(nil, _, {n, b}), do: {n - 1, b}
  defp visit(i, _, {n, b}) when is_integer(i) and i in 0..2_147_483_647, do: {n - 1, b}
  defp visit(_, _, _), do: throw(:invalid)

  defp items([], _, budget), do: budget
  defp items([item | rest], depth, budget), do: items(rest, depth, visit(item, depth, budget))
  defp items(_, _, _), do: throw(:invalid)

  defp charge(text, bytes) when is_binary(text) and byte_size(text) <= bytes do
    if not String.valid?(text) or String.contains?(text, <<0>>), do: throw(:invalid)
    bytes - byte_size(text)
  end

  defp charge(_, _), do: throw(:invalid)
end
