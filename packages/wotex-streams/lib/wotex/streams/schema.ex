defmodule Wotex.Streams.Schema do
  @moduledoc false

  alias Wotex.Streams.Budget

  @external_resource Path.expand("../../../priv/schemas/stream.json", __DIR__)
  @rules JSON.decode!(File.read!(@external_resource))
  @fields @rules
          |> Map.delete("registration")
          |> Map.values()
          |> Enum.filter(&is_map/1)
          |> Enum.flat_map(&Map.keys/1)
          |> Enum.uniq()
  @uint_max 18_446_744_073_709_551_615
  @int_max 9_223_372_036_854_775_807

  @doc false
  @spec error(String.t()) :: {:error, map()}
  def error(code), do: {:error, %{"code" => code, "path" => []}}

  @doc false
  @spec validate(String.t(), term(), term()) :: {:ok, map()} | {:error, map()}
  def validate(name, value, limits) do
    cond do
      not valid_limits?(limits) -> error("invalid_input")
      not Budget.fits?(metadata(name, value), limits) -> error("invalid_input")
      valid?(name, value, limits) -> {:ok, value}
      true -> error("invalid_input")
    end
  end

  @doc false
  @spec valid_limits?(term()) :: boolean()
  def valid_limits?(limits) do
    object?(@rules["limits"], limits, %{}) and
      limits["max_retained_originals"] >= limits["max_pending_controls"] and
      limits["guard_poll_ms"] <= limits["guard_ttl_ms"]
  end

  defp metadata("frame", %{"payload" => _} = frame), do: Map.delete(frame, "payload")
  defp metadata(_, value), do: value

  defp object?(rules, map, limits) when is_map(map) and map_size(map) == map_size(rules) do
    Enum.all?(rules, fn {key, rule} ->
      Map.has_key?(map, key) and valid?(rule, Map.fetch!(map, key), limits)
    end)
  end

  defp object?(_, _, _), do: false

  defp valid?(rule, v, _) when is_list(rule), do: v in rule
  defp valid?(max, v, _) when is_integer(max), do: is_integer(v) and v in 1..max
  defp valid?("id", v, _), do: is_binary(v) and Regex.match?(~r/\A[0-9a-f]{32}\z/, v)
  defp valid?("digest", v, _), do: is_binary(v) and Regex.match?(~r/\A[0-9a-f]{64}\z/, v)
  defp valid?("opaque", v, _), do: is_binary(v) and byte_size(v) in 1..128
  defp valid?("uint", v, _), do: integer?(v, 0, @uint_max)
  defp valid?("int", v, _), do: integer?(v, -@int_max - 1, @int_max)
  defp valid?("duration", v, _), do: integer?(v, 0, @int_max)
  defp valid?("positive_uint", v, _), do: integer?(v, 1, @uint_max)
  defp valid?("parameters", v, _), do: is_map(v)
  defp valid?("binary", v, l), do: is_binary(v) and byte_size(v) <= l["max_frame_bytes"]
  defp valid?("queue", v, l), do: is_integer(v) and v in 0..l["max_stream_queue_bytes"]
  defp valid?("frame_size", v, l), do: valid?(l["max_frame_bytes"], v, l)
  defp valid?("lease", v, l), do: valid?(l["max_lease_ms"], v, l)

  defp valid?("uri", v, _) do
    is_binary(v) and byte_size(v) <= 256 and
      Regex.match?(~r/\A[a-zA-Z][a-zA-Z0-9+.\-]*:[^\s]+\z/u, v) and
      match?({:ok, _}, URI.new(v))
  end

  defp valid?("semver", v, _) do
    is_binary(v) and Regex.match?(~r/\A(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\z/, v)
  end

  defp valid?("clock", v, l) do
    object?(@rules["clock"], v, l) and Integer.gcd(v["rate_n"], v["rate_d"]) == 1
  end

  defp valid?("flags", v, _) do
    is_list(v) and ordered?(v) and Enum.all?(v, &(&1 in @rules["flags"]))
  end

  defp valid?("tracks", v, l), do: collection?(v, "track", "id", l)
  defp valid?("streams", v, l), do: collection?(v, "stream", "stream_id", l)

  defp valid?("roles", v, l), do: set?(v, "uri", l)
  defp valid?("directions", v, l), do: set?(v, @rules["descriptor"]["direction"], l)
  defp valid?("operations", v, l), do: set?(v, @rules["control"]["operation"], l)
  defp valid?("formats", v, l), do: v != [] and valid?("references", v, l)

  defp valid?("references", v, l) do
    is_list(v) and Enum.all?(v, &valid?("reference", &1, l)) and
      ordered?(Enum.map(v, &{&1["id"], &1["version"], &1["sha256"]}))
  end

  defp valid?("path", v, l) do
    is_list(v) and length(v) <= l["max_depth"] and
      Enum.all?(v, &(&1 in @fields or (is_integer(&1) and &1 in 0..(l["max_nodes"] - 1))))
  end

  defp valid?("status", v, l) do
    object?(@rules["status"], v, l) and
      Enum.sum_by(v["streams"], & &1["queued_bytes"]) <= l["max_total_queue_bytes"]
  end

  defp valid?("control", v, l) do
    object?(@rules["control"], v, l) and parameters?(v["operation"], v["payload"], l)
  end

  defp valid?(rule, v, l) do
    if String.ends_with?(rule, "?") do
      is_nil(v) or valid?(String.trim_trailing(rule, "?"), v, l)
    else
      object?(Map.fetch!(@rules, rule), v, l)
    end
  end

  defp parameters?("renew", payload, l), do: valid?("renew", payload, l)
  defp parameters?(_, payload, _), do: payload == %{}

  defp integer?(v, minimum, maximum) when is_binary(v) and byte_size(v) in 1..20 do
    case Integer.parse(v) do
      {number, ""} -> number in minimum..maximum and Integer.to_string(number) == v
      _ -> false
    end
  end

  defp integer?(_, _, _), do: false

  defp collection?(v, kind, key, limits) do
    is_list(v) and length(v) in 1..limits["max_streams"] and
      Enum.all?(v, &valid?(kind, &1, limits)) and ordered?(Enum.map(v, & &1[key]))
  end

  defp set?([_ | _] = values, rule, limits) do
    Enum.all?(values, &valid?(rule, &1, limits)) and ordered?(values)
  end

  defp set?(_, _, _), do: false

  defp ordered?(values), do: values == Enum.sort(Enum.uniq(values))
end
