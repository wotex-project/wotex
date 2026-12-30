defmodule Wotex.Directory.OrderedEntries do
  @moduledoc false

  alias Wotex.Directory.Entry

  @doc "Checks the bound and strict identifier order before validating any documents."
  @spec valid?(term(), pos_integer(), (Entry.t() -> boolean())) :: boolean()
  def valid?(entries, limit, accepts?) when is_integer(limit) and limit > 0 do
    ordered?(entries, limit, nil) and Enum.all?(entries, &(Entry.valid?(&1) and accepts?.(&1)))
  end

  def valid?(_, _, _), do: false

  defp ordered?([], _, _), do: true

  defp ordered?([%Entry{identifier: id} | rest], remaining, previous)
       when remaining > 0 and is_binary(id) and (is_nil(previous) or id > previous) do
    ordered?(rest, remaining - 1, id)
  end

  defp ordered?(_, _, _), do: false
end
