defmodule Wotex.Lab.Rehearsal.Plan do
  @moduledoc false

  @max 9_007_199_254_740_991

  @doc "Validates all roles, domains and bounds before replay begins."
  @spec valid?(term()) :: boolean()
  def valid?(%{channels: channels, rule: rule} = plan)
      when map_size(plan) == 2 and map_size(channels) in 1..32 and not is_struct(channels) do
    Enum.all?(channels, &channel?/1) and rule?(rule, channels)
  end

  def valid?(_), do: false

  @doc "Checks one literal against an admitted channel domain."
  @spec fits?(tuple() | :boolean, term()) :: boolean()
  def fits?(:boolean, value), do: is_boolean(value)
  def fits?({_, min, max, _}, value), do: is_integer(value) and min <= value and value <= max

  defp id?(id) when is_binary(id) and byte_size(id) in 1..32,
    do: Regex.match?(~r/\A[a-z][a-z0-9-]*\z/, id)

  defp id?(_), do: false

  defp channel?({id, %{source: source, domain: domain, max_age_ms: age} = channel})
       when map_size(channel) == 3 and age in 1..3_600_000 do
    id?(id) and id?(source) and domain?(domain)
  end

  defp channel?(_), do: false

  defp domain?(:boolean), do: true

  defp domain?({kind, low, high, unit})
       when kind in [:integer, :counter] and low in -@max..@max and high in -@max..@max and
              low < high and byte_size(unit) in 1..24 and is_binary(unit) do
    (kind == :integer or low >= 0) and Regex.match?(~r/\A[ -~]+\z/, unit)
  end

  defp domain?(_), do: false

  defp rule?(nil, _), do: true

  defp rule?(
         %{
           trigger: trigger,
           manual: manual,
           feedback: feedback,
           action: action,
           desired: desired,
           guards: guards,
           hold_ms: hold,
           timeout_ms: timeout
         } = rule,
         channels
       )
       when map_size(rule) == 8 and hold in 0..3_600_000 and timeout in 1..60_000 do
    roles = [trigger, manual, feedback]

    id?(action) and boolean?(channels, trigger) and
      (is_nil(manual) or boolean?(channels, manual)) and
      output?(channels, feedback, desired) and Enum.uniq(roles) == roles and
      guards?(channels, guards, roles, 8)
  end

  defp rule?(_, _), do: false

  defp boolean?(channels, id), do: id?(id) and match?(%{domain: :boolean}, channels[id])

  defp output?(channels, id, desired) do
    with true <- id?(id),
         %{domain: domain} <- channels[id],
         false <- match?({:counter, _, _, _}, domain) do
      fits?(domain, desired)
    else
      _ -> false
    end
  end

  defp guards?(_, [], _, _), do: true

  defp guards?(channels, [{id, op, literal} | rest], seen, left)
       when left > 0 and op in [:eq, :lt, :gt] do
    with true <- id?(id) and id not in seen,
         %{domain: domain} <- channels[id],
         true <- op == :eq or domain != :boolean,
         true <- fits?(domain, literal) do
      guards?(channels, rest, [id | seen], left - 1)
    else
      _ -> false
    end
  end

  defp guards?(_, _, _, _), do: false
end
