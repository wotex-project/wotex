defmodule WotexContinuum.CanonicalJSON do
  @moduledoc """
  Writes JSON so that the same value always gives the same bytes.

  Use this to calculate a digest. Keys are sorted by their UTF-8 bytes and there are no spaces.
  This is **not** the standard form of RFC 8785, so do not compare digests with tools that use that.

  Texts and numbers are not changed: two ways to write the same accented letter stay different.
  First turn a message into a map with its `to_map/1`; structs are refused. Errors say where in the
  value the problem is.
  """

  alias WotexContinuum.Error

  @doc "Writes a value as JSON with sorted keys, so the same value always gives the same bytes."
  @spec encode(term()) :: {:ok, binary()} | {:error, Error.t()}
  def encode(value) do
    with {:ok, iodata} <- encode_value(value, Error.root()) do
      {:ok, IO.iodata_to_binary(iodata)}
    end
  end

  defp encode_value(nil, _), do: {:ok, "null"}
  defp encode_value(true, _), do: {:ok, "true"}
  defp encode_value(false, _), do: {:ok, "false"}
  defp encode_value(value, _) when is_integer(value), do: {:ok, Integer.to_string(value)}

  defp encode_value(value, path) when is_float(value) do
    case Jason.encode(value) do
      {:ok, encoded} -> {:ok, encoded}
      {:error, _} -> Error.error(:invalid_number, :encode, path, "expected a finite JSON number")
    end
  end

  defp encode_value(value, path) when is_binary(value) do
    if String.valid?(value) do
      case Jason.encode(value) do
        {:ok, encoded} -> {:ok, encoded}
        {:error, _} -> Error.error(:invalid_string, :encode, path, "cannot encode the string")
      end
    else
      Error.error(:invalid_utf8, :encode, path, "expected valid UTF-8")
    end
  end

  defp encode_value(value, path) when is_list(value) do
    with {:ok, items} <- encode_list(value, path) do
      {:ok, [?[, Enum.intersperse(items, ?,), ?]]}
    end
  end

  defp encode_value(value, path) when is_map(value) and not is_struct(value) do
    with {:ok, pairs} <- encode_map(value, path) do
      {:ok, [?{, Enum.intersperse(pairs, ?,), ?}]}
    end
  end

  defp encode_value(_, path),
    do: Error.error(:invalid_json_value, :encode, path, "expected a JSON value")

  defp encode_list(values, path) do
    values
    |> Enum.with_index()
    |> Enum.reduce_while({:ok, []}, fn {value, index}, {:ok, acc} ->
      case encode_value(value, Error.child(path, index)) do
        {:ok, encoded} -> {:cont, {:ok, [encoded | acc]}}
        {:error, _} = error -> {:halt, error}
      end
    end)
    |> reverse_result()
  end

  defp encode_map(map, path) do
    cond do
      not Enum.all?(map, fn {key, _} -> is_binary(key) end) ->
        Error.error(:invalid_key, :encode, path, "JSON object keys must be strings")

      not Enum.all?(map, fn {key, _} -> String.valid?(key) end) ->
        Error.error(:invalid_utf8, :encode, path, "expected valid UTF-8 object key")

      true ->
        map
        |> Enum.sort_by(fn {key, _} -> key end)
        |> Enum.reduce_while({:ok, []}, &encode_pair(&1, &2, path))
        |> reverse_result()
    end
  end

  defp encode_pair({key, value}, {:ok, acc}, path) do
    key_path = Error.child(path, key)

    with {:ok, encoded_key} <- encode_value(key, key_path),
         {:ok, encoded_value} <- encode_value(value, key_path) do
      {:cont, {:ok, [[encoded_key, ?:, encoded_value] | acc]}}
    else
      {:error, _} = error -> {:halt, error}
    end
  end

  defp reverse_result({:ok, values}), do: {:ok, Enum.reverse(values)}
  defp reverse_result({:error, _} = error), do: error
end
