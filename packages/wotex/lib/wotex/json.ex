defmodule Wotex.JSON do
  @moduledoc """
  Reads and writes JSON that you do not trust.

  | Function | Does |
  | --- | --- |
  | `decode/2` | Reads JSON. The size and depth are checked before the values are made |
  | `validate/2` | Checks a value that was decoded by something else |
  | `encode/2` | Writes JSON with sorted keys, so the same value always gives the same text |

  A key that occurs twice in an object is an error. `Wotex.JSON.Limits` lists the limits. The sorted form is not RFC 8785, so
  use it only to compare with other output of WoTEx.

  ## Examples

      iex> Wotex.JSON.encode(%{"b" => 1, "a" => 2})
      {:ok, ~s({"a":2,"b":1})}
  """

  alias Wotex.Error
  alias Wotex.JSON.Limits

  @type json_scalar :: nil | boolean() | number() | String.t()
  @type json_value :: json_scalar() | [json_value()] | %{String.t() => json_value()}

  @doc "Reads JSON and checks its limits."
  @spec decode(binary(), keyword()) :: {:ok, json_value()} | {:error, Error.t()}
  def decode(json, opts \\ [])

  def decode(json, opts) when is_binary(json) do
    with {:ok, limits} <- Limits.new(opts),
         :ok <- preflight(json, limits),
         {:ok, decoded} <- jason_decode(json),
         {:ok, normalized, _} <- normalize(decoded, [], 0, limits) do
      {:ok, normalized}
    end
  end

  def decode(_, _) do
    {:error, Error.new(:invalid_input, :parse, "JSON input must be binary")}
  end

  @doc "Validates native JSON-value semantics and configured resource limits."
  @spec validate(term(), keyword()) :: :ok | {:error, Error.t()}
  def validate(value, opts \\ []) do
    with {:ok, limits} <- Limits.new(opts),
         {:ok, _, _} <- walk(value, 0, [], 0, 0, limits) do
      :ok
    end
  end

  @doc "Encodes a valid JSON value with recursively sorted object keys."
  @spec encode(json_value(), keyword()) :: {:ok, binary()} | {:error, Error.t()}
  def encode(value, opts \\ []) do
    with :ok <- validate(value, opts) do
      {:ok, IO.iodata_to_binary(encode_value(value))}
    end
  end

  @doc "Escapes one RFC 6901 JSON Pointer path segment."
  @spec pointer_segment(String.t()) :: String.t()
  def pointer_segment(segment) do
    segment
    |> String.replace("~", "~0")
    |> String.replace("/", "~1")
  end

  @doc "Appends one member name to a JSON Pointer, escaping it as RFC 6901 requires."
  @spec join_pointer(String.t(), String.t()) :: String.t()
  def join_pointer(pointer, member), do: join(pointer, member)

  @doc "Resolves an RFC 6901 JSON Pointer against a JSON-compatible value."
  @spec resolve_pointer(json_value(), String.t()) :: {:ok, json_value()} | :error
  def resolve_pointer(value, ""), do: {:ok, value}

  def resolve_pointer(value, "/" <> pointer) do
    pointer
    |> String.split("/")
    |> Enum.map(&unescape_segment/1)
    |> Enum.reduce_while({:ok, value}, fn segment, {:ok, current} ->
      case step(current, segment) do
        {:ok, next} -> {:cont, {:ok, next}}
        :error -> {:halt, :error}
      end
    end)
  end

  def resolve_pointer(_, _), do: :error

  defp step(current, segment) when is_map(current), do: Map.fetch(current, segment)

  defp step(current, segment) when is_list(current) do
    case Integer.parse(segment) do
      {index, ""} when index >= 0 and index < length(current) -> {:ok, Enum.at(current, index)}
      _ -> :error
    end
  end

  defp step(_, _), do: :error

  defp unescape_segment(segment) do
    segment
    |> String.replace("~1", "/")
    |> String.replace("~0", "~")
  end

  defp preflight(json, %Limits{} = limits) do
    cond do
      byte_size(json) > limits.max_bytes ->
        {:error,
         Error.new(:byte_limit_exceeded, :parse, "JSON exceeds the configured byte limit", "/", %{
           bytes: byte_size(json),
           max_bytes: limits.max_bytes
         })}

      not String.valid?(json, :fast_ascii) ->
        {:error, Error.new(:invalid_string, :parse, "JSON source must be valid UTF-8", "/")}

      true ->
        scan(json, 0, limits)
    end
  end

  defp scan(<<>>, _, _), do: :ok

  defp scan(<<?", rest::binary>>, depth, limits),
    do: scan_string(rest, limits.max_string_bytes, depth, limits)

  defp scan(<<byte, rest::binary>>, depth, limits) when byte in [?{, ?[] do
    if depth + 1 > limits.max_depth do
      {:error,
       Error.new(:depth_limit_exceeded, :parse, "JSON exceeds the configured nesting depth", "/", %{
         max_depth: limits.max_depth
       })}
    else
      scan(rest, depth + 1, limits)
    end
  end

  defp scan(<<byte, rest::binary>>, depth, limits) when byte in [?}, ?]] do
    scan(rest, max(depth - 1, 0), limits)
  end

  defp scan(<<_, rest::binary>>, depth, limits), do: scan(rest, depth, limits)

  # Preflight and encoding can skip the same runs of ordinary text.
  defguardp is_plain(byte) when byte >= 0x20 and byte != ?" and byte != ?\\

  # Count source bytes inside each pair of quotes, including both bytes of
  # an escape even when the escaped character is the final one.
  defp scan_string(<<?\\, _, rest::binary>>, left, depth, limits) do
    if left >= 2,
      do: scan_string(rest, left - 2, depth, limits),
      else: source_string_limit(limits)
  end

  defp scan_string(<<?", rest::binary>>, _, depth, limits), do: scan(rest, depth, limits)
  defp scan_string(<<>>, _, _, _), do: :ok

  defp scan_string(<<a, b, c, d, e, f, g, h, rest::binary>>, left, depth, limits)
       when left >= 8 and is_plain(a) and is_plain(b) and is_plain(c) and is_plain(d) and
              is_plain(e) and
              is_plain(f) and is_plain(g) and is_plain(h),
       do: scan_string(rest, left - 8, depth, limits)

  defp scan_string(<<_, rest::binary>>, left, depth, limits) do
    if left > 0,
      do: scan_string(rest, left - 1, depth, limits),
      else: source_string_limit(limits)
  end

  defp source_string_limit(limits) do
    {:error,
     Error.new(
       :string_limit_exceeded,
       :parse,
       "JSON string exceeds the configured byte limit",
       "/",
       %{max_string_bytes: limits.max_string_bytes}
     )}
  end

  defp jason_decode(json) do
    case Jason.decode(json, objects: :ordered_objects, strings: :copy) do
      {:ok, decoded} ->
        {:ok, decoded}

      {:error, reason} ->
        {:error,
         Error.new(:invalid_json, :parse, "JSON could not be decoded", "/", %{
           reason: Exception.message(reason)
         })}
    end
  end

  # Both walks carry their counters as arguments: they visit every value of a
  # document, so a state map for each one would cost more than the checks.
  defp normalize(_, path, nodes, %{max_nodes: max_nodes}) when nodes >= max_nodes,
    do: {:error, node_limit(path, max_nodes)}

  defp normalize(%Jason.OrderedObject{values: pairs}, path, nodes, limits) do
    with :ok <- check_collection(length(pairs), path, limits),
         do: normalize_members(pairs, %{}, path, nodes + 1, limits)
  end

  defp normalize(values, path, nodes, limits) when is_list(values) do
    with :ok <- check_collection(length(values), path, limits),
         do: normalize_items(values, 0, [], path, nodes + 1, limits)
  end

  defp normalize(value, _, nodes, _), do: {:ok, value, nodes + 1}

  defp normalize_members([], members, _, nodes, _), do: {:ok, members, nodes}

  defp normalize_members([{key, _} | _], members, path, _, _) when is_map_key(members, key) do
    {:error,
     Error.new(
       :duplicate_member,
       :parse,
       "JSON object member is duplicated",
       pointer([key | path])
     )}
  end

  defp normalize_members([{key, child} | rest], members, path, nodes, limits) do
    with {:ok, normalized, nodes} <- normalize(child, [key | path], nodes, limits),
         do: normalize_members(rest, Map.put(members, key, normalized), path, nodes, limits)
  end

  defp normalize_items([], _, reversed, _, nodes, _), do: {:ok, Enum.reverse(reversed), nodes}

  defp normalize_items([child | rest], index, reversed, path, nodes, limits) do
    with {:ok, normalized, nodes} <- normalize(child, [index | path], nodes, limits),
         do: normalize_items(rest, index + 1, [normalized | reversed], path, nodes, limits)
  end

  # Returns the number of values and string bytes seen so far.
  defp walk(_, _, path, nodes, _, %{max_nodes: max_nodes}) when nodes >= max_nodes,
    do: {:error, node_limit(path, max_nodes)}

  defp walk(value, _, path, nodes, bytes, limits) when is_binary(value) do
    with updated when is_integer(updated) <- string_bytes(value, path, bytes, limits),
         do: {:ok, nodes + 1, updated}
  end

  defp walk(value, _, _, nodes, bytes, _)
       when is_nil(value) or is_boolean(value) or is_number(value),
       do: {:ok, nodes + 1, bytes}

  defp walk(value, depth, path, _, _, %{max_depth: max_depth})
       when depth >= max_depth and (is_list(value) or is_non_struct_map(value)),
       do: {:error, depth_limit(path, max_depth)}

  defp walk(values, depth, path, nodes, bytes, limits) when is_list(values),
    do: walk_items(values, 0, depth + 1, path, nodes + 1, bytes, limits)

  defp walk(value, depth, path, nodes, bytes, limits) when is_non_struct_map(value) do
    with :ok <- check_collection(map_size(value), path, limits),
         do: walk_members(Map.to_list(value), depth + 1, path, nodes + 1, bytes, limits)
  end

  defp walk(_, _, path, _, _, _) do
    {:error,
     Error.new(:invalid_json_value, :value, "Value cannot be represented in JSON", pointer(path))}
  end

  defp walk_items([], _, _, _, nodes, bytes, _), do: {:ok, nodes, bytes}

  defp walk_items([value | rest], index, depth, path, nodes, bytes, limits) do
    with :ok <- check_collection(index + 1, path, limits),
         {:ok, nodes, bytes} <-
           walk(value, depth, [index | path], nodes, bytes, limits),
         do: walk_items(rest, index + 1, depth, path, nodes, bytes, limits)
  end

  defp walk_items(_, _, _, path, _, _, _) do
    {:error,
     Error.new(
       :invalid_json_value,
       :value,
       "JSON arrays must be proper lists",
       pointer(path)
     )}
  end

  defp walk_members([], _, _, nodes, bytes, _), do: {:ok, nodes, bytes}

  defp walk_members([{key, child} | rest], depth, path, nodes, bytes, limits)
       when is_binary(key) do
    with bytes when is_integer(bytes) <- string_bytes(key, path, bytes, limits),
         {:ok, nodes, bytes} <-
           walk(child, depth, [key | path], nodes, bytes, limits),
         do: walk_members(rest, depth, path, nodes, bytes, limits)
  end

  defp walk_members([{key, _} | _], _, path, _, _, _) do
    {:error,
     Error.new(
       :non_string_key,
       :value,
       "JSON object keys must be strings",
       pointer(path),
       %{key: inspect(key, limit: 10, printable_limit: 40)}
     )}
  end

  # Most keys are short. Check the high bits of up to seven bytes at once.
  # OTP returns a binary only for complete UTF-8. Limit this path to short
  # strings because its error tuple can include the converted prefix.
  @compile {:inline, valid_text?: 1}
  defp valid_text?(text) when byte_size(text) <= 64 do
    (byte_size(text) <= 7 and Bitwise.band(:binary.decode_unsigned(text), 0x80808080808080) == 0) or
      is_binary(:unicode.characters_to_binary(text))
  end

  defp valid_text?(text), do: String.valid?(text, :fast_ascii)

  defp string_bytes(value, path, bytes, limits) do
    size = byte_size(value)

    cond do
      not valid_text?(value) ->
        {:error,
         Error.new(
           :invalid_string,
           :value,
           "JSON strings must contain valid UTF-8",
           pointer(path)
         )}

      size > limits.max_string_bytes ->
        {:error, string_limit(path, limits.max_string_bytes)}

      bytes + size > limits.max_bytes ->
        {:error,
         Error.new(
           :byte_limit_exceeded,
           :value,
           "JSON string payload exceeds the configured byte limit",
           pointer(path),
           %{max_bytes: limits.max_bytes}
         )}

      true ->
        bytes + size
    end
  end

  defp check_collection(size, path, %{max_collection_size: max}) when size > max do
    {:error,
     Error.new(
       :collection_limit_exceeded,
       :value,
       "JSON container exceeds the configured member limit",
       pointer(path),
       %{max_collection_size: max}
     )}
  end

  defp check_collection(_, _, _), do: :ok

  defp node_limit(path, max_nodes) do
    Error.new(
      :node_limit_exceeded,
      :value,
      "JSON value exceeds the configured node limit",
      pointer(path),
      %{max_nodes: max_nodes}
    )
  end

  defp depth_limit(path, max_depth) do
    Error.new(
      :depth_limit_exceeded,
      :value,
      "JSON value exceeds the configured nesting depth",
      pointer(path),
      %{
        max_depth: max_depth
      }
    )
  end

  defp string_limit(path, max_string_bytes) do
    Error.new(
      :string_limit_exceeded,
      :value,
      "JSON string exceeds the configured byte limit",
      pointer(path),
      %{
        max_string_bytes: max_string_bytes
      }
    )
  end

  defp encode_value(value) when is_map(value) do
    members = List.keysort(Map.to_list(value), 0)
    [?{, encode_members(members), ?}]
  end

  defp encode_value(value) when is_list(value), do: [?[, encode_items(value), ?]]
  defp encode_value(value) when is_binary(value), do: encode_string(value)
  defp encode_value(value) when is_integer(value), do: Integer.to_string(value)
  defp encode_value(nil), do: "null"
  defp encode_value(true), do: "true"
  defp encode_value(false), do: "false"
  defp encode_value(value), do: Jason.encode_to_iodata!(value)

  defp encode_members([]), do: []
  defp encode_members([member]), do: encode_member(member)
  defp encode_members([member | rest]), do: [encode_member(member), ?, | encode_members(rest)]

  defp encode_member({key, child}), do: [encode_string(key), ?: | encode_value(child)]

  defp encode_items([]), do: []
  defp encode_items([item]), do: encode_value(item)
  defp encode_items([item | rest]), do: [encode_value(item), ?, | encode_items(rest)]

  # Validation has already established UTF-8, so a string without a quote,
  # backslash or control character is its own JSON text.
  defp encode_string(value) do
    if verbatim?(value), do: [?", value, ?"], else: Jason.encode_to_iodata!(value)
  end

  defp verbatim?(<<a, b, c, d, e, f, g, h, rest::binary>>)
       when is_plain(a) and is_plain(b) and is_plain(c) and is_plain(d) and is_plain(e) and
              is_plain(f) and is_plain(g) and is_plain(h),
       do: verbatim?(rest)

  defp verbatim?(<<byte, rest::binary>>) when is_plain(byte), do: verbatim?(rest)
  defp verbatim?(rest), do: rest == <<>>

  # Segments stay unescaped and innermost first; only a failure needs their text.
  defp pointer(segments), do: List.foldr(segments, "/", &join(&2, &1))

  defp join("/", segment), do: "/" <> pointer_segment(to_string(segment))
  defp join(path, segment), do: path <> "/" <> pointer_segment(to_string(segment))
end
