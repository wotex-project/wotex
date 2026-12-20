defmodule Wotex.Lab.Check.ReferenceSummary do
  @moduledoc false

  @type summary ::
          {:ok, %{tests: pos_integer(), failures: non_neg_integer(), excluded: non_neg_integer()}}
          | {:error, :invalid_summary}

  # Start at the first possible summary. A second summary or any trailing
  # diagnostic invalidates this receipt even when the process exited cleanly.
  @start ~r/^(?:Result:|Failed:|[0-9]+ (?:tests?|doctests?|propert(?:y|ies)), )/m
  @current ~r/\AResult: (\d{1,9})(?:\/(\d{1,9}))? passed(?: \(([^()\r\n]+)\))?(?:, (\d{1,9}) excluded)?(?:\r?\nFailed: ([^\r\n]+))?\r?\n?\z/
  @legacy ~r/\A([^\r\n]+), (\d{1,9}) failures?(?:, (\d{1,9}) excluded)?\r?\n?\z/
  @count ~r/\A(\d{1,9})(?:\/(\d{1,9}))? (tests?|doctests?|propert(?:y|ies))\z/
  @invalid {:error, :invalid_summary}

  @spec parse(term()) :: summary()
  def parse(output) when is_binary(output) and byte_size(output) <= 8_388_608 do
    with [{index, _}] <- Regex.run(@start, output, return: :index),
         size when size <= 512 <- byte_size(output) - index do
      decode(binary_part(output, index, size))
    else
      _ -> @invalid
    end
  end

  def parse(_), do: @invalid

  @spec successful?(integer(), summary()) :: boolean()
  def successful?(0, {:ok, %{tests: tests, failures: 0}}) when tests > 0, do: true
  def successful?(_, _), do: false

  defp decode("Result:" <> _ = line) do
    with [passed, total, types, excluded, failed] <- fields(@current, line, 5),
         executed = if(total == "", do: integer(passed), else: integer(total)),
         failures = executed - integer(passed),
         true <- total == "" == (failures == 0),
         true <- breakdown?(types, failed, executed, failures) do
      admit(executed, failures, integer(excluded))
    else
      _ -> @invalid
    end
  end

  defp decode(line) do
    with [types, failures, excluded] <- fields(@legacy, line, 3),
         {:ok, counts} <- counts(types, false) do
      admit(sum(counts, :total) - integer(excluded), integer(failures), integer(excluded))
    else
      _ -> @invalid
    end
  end

  defp breakdown?("", "", _, 0), do: true

  defp breakdown?("", failed, _, failures) do
    case counts(failed, false) do
      {:ok, counts} -> map_size(counts) == 1 and sum(counts, :total) == failures
      _ -> false
    end
  end

  defp breakdown?(types, failed, executed, failures) do
    with {:ok, by_type} <- counts(types, failures > 0),
         true <- map_size(by_type) > 1 and sum(by_type, :total) == executed,
         true <- sum(by_type, :failed) == failures do
      expected =
        for {type, %{failed: n}} <- by_type, n > 0, into: %{}, do: {type, %{total: n, failed: 0}}

      if failures == 0, do: failed == "", else: counts(failed, false) == {:ok, expected}
    else
      _ -> false
    end
  end

  defp counts(types, fraction?) do
    types
    |> :binary.split(", ", [:global])
    |> Enum.reduce_while({:ok, %{}}, fn part, {:ok, counts} ->
      with [value, denominator, type] <- fields(@count, part, 3),
           true <- denominator != "" == fraction?,
           total = integer(if fraction?, do: denominator, else: value),
           true <- total > 0 and integer(value) <= total,
           name = String.replace_suffix(type, "ies", "y") |> String.trim_trailing("s"),
           false <- Map.has_key?(counts, name) do
        count = %{total: total, failed: total - integer(value)}
        {:cont, {:ok, Map.put(counts, name, count)}}
      else
        _ -> {:halt, @invalid}
      end
    end)
  end

  defp fields(regex, line, size) do
    case Regex.run(regex, line, capture: :all_but_first) do
      nil -> nil
      values -> values ++ List.duplicate("", size - length(values))
    end
  end

  defp sum(counts, field), do: Enum.sum_by(counts, fn {_, count} -> Map.fetch!(count, field) end)

  defp admit(total, failed, excluded)
       when total > 0 and failed >= 0 and failed <= total and excluded >= 0,
       do: {:ok, %{tests: total, failures: failed, excluded: excluded}}

  defp admit(_, _, _), do: @invalid

  defp integer(""), do: 0
  defp integer(value), do: String.to_integer(value)
end
