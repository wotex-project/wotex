defmodule Wotex.Binding.MQTT.Topic do
  @moduledoc """
  Checks topics and topic filters, and compares them.

  | Function | Use |
  | --- | --- |
  | `validate_name/1` | A topic to publish to. No wildcards |
  | `validate_filter/1` | A filter to subscribe to |
  | `normalize_filters/1` | One filter or a non-empty proper list of at most 256 |
  | `matches?/2` | Whether a topic fits a filter |

  In a filter, `+` stands for one complete level, and `#` for everything after it. `#` must be the last level.
  A filter that starts with a wildcard does not match topics that start with `$`. Shared subscriptions
  (`$share/group/filter`) need a group without wildcards.

  Your broker can have stricter rules.
  """

  alias Wotex.Binding.MQTT.Error

  @max_bytes 65_535
  @max_filters 256

  @doc "Validates an MQTT Topic Name."
  @spec validate_name(term()) :: :ok | {:error, Error.t()}
  def validate_name(name) do
    with :ok <- validate_common(name, :invalid_topic_name, "Topic Name"),
         false <- wildcard?(name) do
      :ok
    else
      true ->
        {:error,
         Error.new(
           :topic_name_contains_wildcard,
           :topic,
           :protocol,
           "Topic Name must not contain wildcard characters"
         )}

      {:error, %Error{} = error} ->
        {:error, error}
    end
  end

  @doc "Validates an MQTT Topic Filter, including MQTT 5 shared syntax."
  @spec validate_filter(term()) :: :ok | {:error, Error.t()}
  def validate_filter(filter) do
    with {:ok, _} <- checked_filter(filter), do: :ok
  end

  defp checked_filter(filter) do
    with :ok <- validate_common(filter, :invalid_topic_filter, "Topic Filter"),
         {:ok, inner} <- effective_filter(filter),
         true <- valid_filter_levels?(inner) do
      {:ok, inner}
    else
      false ->
        {:error,
         Error.new(
           :invalid_topic_filter_wildcard,
           :topic,
           :protocol,
           "Topic Filter contains a malformed wildcard"
         )}

      {:error, %Error{} = error} ->
        {:error, error}
    end
  end

  @doc "Normalizes one Topic Filter or a non-empty proper list of Topic Filters."
  @spec normalize_filters(term()) :: {:ok, [String.t()]} | {:error, Error.t()}
  def normalize_filters(filter) when is_binary(filter), do: normalize_filters([filter])

  def normalize_filters(filters) when is_list(filters) and filters != [],
    do: normalize_filter_list(filters, @max_filters, [])

  def normalize_filters(_), do: invalid_filters()

  defp invalid_filters do
    {:error,
     Error.new(
       :invalid_topic_filters,
       :topic,
       :protocol,
       "mqv:filter must be a Topic Filter or a non-empty list of Topic Filters"
     )}
  end

  @doc "Returns whether a valid Topic Filter matches a valid Topic Name."
  @spec matches?(String.t(), String.t()) :: boolean()
  def matches?(filter, name) do
    with {:ok, inner} <- checked_filter(filter),
         :ok <- validate_name(name) do
      matches_name?(inner, name)
    else
      _ -> false
    end
  end

  defp validate_common(value, code, label) when is_binary(value) do
    cond do
      value == "" ->
        {:error, Error.new(code, :topic, :protocol, "#{label} must contain at least one character")}

      byte_size(value) > @max_bytes ->
        {:error,
         Error.new(
           code,
           :topic,
           :protocol,
           "#{label} exceeds the MQTT UTF-8 encoded string limit",
           %{
             max_bytes: @max_bytes
           }
         )}

      not String.valid?(value) ->
        {:error, Error.new(code, :topic, :protocol, "#{label} must be valid UTF-8")}

      String.contains?(value, <<0>>) ->
        {:error, Error.new(code, :topic, :protocol, "#{label} must not contain the null character")}

      true ->
        :ok
    end
  end

  defp validate_common(_, code, label),
    do: {:error, Error.new(code, :topic, :protocol, "#{label} must be a string")}

  defp normalize_filter_list([], _, valid), do: {:ok, Enum.reverse(valid)}

  defp normalize_filter_list([_ | _], 0, _) do
    {:error,
     Error.new(
       :too_many_topic_filters,
       :topic,
       :protocol,
       "Topic Filter list exceeds the package cardinality limit",
       %{max_filters: @max_filters}
     )}
  end

  defp normalize_filter_list([filter | filters], remaining, valid) do
    case validate_filter(filter) do
      :ok -> normalize_filter_list(filters, remaining - 1, [filter | valid])
      {:error, %Error{} = error} -> {:error, error}
    end
  end

  defp normalize_filter_list(_, _, _), do: invalid_filters()

  defp effective_filter("$share/" <> remainder) do
    case :binary.split(remainder, "/") do
      [group, filter]
      when group != "" and filter != "" ->
        if wildcard?(group), do: invalid_shared_filter(), else: {:ok, filter}

      _ ->
        invalid_shared_filter()
    end
  end

  defp effective_filter(filter), do: {:ok, filter}

  defp invalid_shared_filter do
    {:error,
     Error.new(
       :invalid_shared_topic_filter,
       :topic,
       :protocol,
       "shared Topic Filter must contain a group and a Topic Filter"
     )}
  end

  defp wildcard?(value), do: String.contains?(value, "+") or String.contains?(value, "#")

  # Check the multi-level wildcard once, then scan disjoint spans for '+'.
  # Empty levels and long literal prefixes never need their own lists.
  defp valid_filter_levels?(filter) do
    case :binary.match(filter, "#") do
      :nomatch ->
        valid_single_levels?(filter)

      {at, 1} ->
        at == byte_size(filter) - 1 and starts_level?(filter, at) and valid_single_levels?(filter)
    end
  end

  defp valid_single_levels?("+/" <> rest), do: valid_single_levels?(rest)

  defp valid_single_levels?(filter) do
    case :binary.match(filter, "+") do
      :nomatch -> true
      {at, 1} -> starts_level?(filter, at) and valid_after_plus?(filter, at + 1)
    end
  end

  defp starts_level?(filter, at), do: at == 0 or :binary.at(filter, at - 1) == ?/

  defp valid_after_plus?(filter, next) when next == byte_size(filter), do: true

  defp valid_after_plus?(filter, next) do
    :binary.at(filter, next) == ?/ and valid_single_levels?(drop(filter, next + 1))
  end

  defp matches_name?(<<byte, _::binary>>, "$" <> _) when byte in [?+, ?#], do: false
  defp matches_name?(filter, name) when filter == name, do: true
  defp matches_name?(filter, name), do: match_levels(filter, name, 0, 0, 0)

  # The cursors move over validated bytes. Scan short levels in place
  # and let the binary functions skip long spans after the first bytes.
  @probe_bytes 8
  defp match_levels(filter, name, i, j, _) when i == byte_size(filter), do: j == byte_size(name)

  defp match_levels(filter, name, i, j, @probe_bytes) do
    skip = :binary.longest_common_prefix([drop(filter, i), drop(name, j)])
    match_levels(filter, name, i + skip, j + skip, 0)
  end

  defp match_levels(filter, name, i, j, run) do
    case :binary.at(filter, i) do
      ?# ->
        true

      ?+ ->
        match_levels(filter, name, i + 1, skip_level(name, j, 0), 0)

      # A trailing /# also matches its parent without the separator.
      ?/ when j == byte_size(name) ->
        i == byte_size(filter) - 2 and :binary.last(filter) == ?#

      literal ->
        j < byte_size(name) and :binary.at(name, j) == literal and
          match_levels(filter, name, i + 1, j + 1, run + 1)
    end
  end

  defp skip_level(name, j, _) when j == byte_size(name), do: j

  defp skip_level(name, j, @probe_bytes) do
    case :binary.match(name, "/", scope: {j, byte_size(name) - j}) do
      :nomatch -> byte_size(name)
      {at, 1} -> at
    end
  end

  defp skip_level(name, j, run) do
    if :binary.at(name, j) == ?/, do: j, else: skip_level(name, j + 1, run + 1)
  end

  defp drop(bytes, count), do: binary_part(bytes, count, byte_size(bytes) - count)
end
