defmodule Wotex.Nx.Options do
  @moduledoc """
  Checks the options of functions in this package.

  This is an internal helper. It refuses an option that is unknown or occurs twice, and names it in
  the error. The function itself checks the values.

  ## Examples

      iex> Wotex.Nx.Options.validate([missing: :error], [:missing], :invalid_options, :construction)
      :ok
  """

  alias Wotex.Nx.Error

  @doc "Checks option names and keyword structure with an operation-owned error code and phase."
  @spec validate(term(), [atom()], atom(), Error.phase()) :: :ok | {:error, Error.t()}
  def validate(options, allowed, code, phase) when is_list(options) and is_list(allowed) do
    cond do
      not Keyword.keyword?(options) ->
        invalid(code, phase, nil, "options must be a unique keyword list")

      duplicate_keys?(options) ->
        invalid(code, phase, nil, "option keys must be unique")

      pair = Enum.find(options, fn {name, _} -> name not in allowed end) ->
        invalid(code, phase, elem(pair, 0), "option is not supported")

      true ->
        :ok
    end
  end

  def validate(_, _, code, phase) do
    invalid(code, phase, nil, "options must be a unique keyword list")
  end

  defp duplicate_keys?(options) do
    keys = Keyword.keys(options)
    length(keys) != MapSet.size(MapSet.new(keys))
  end

  defp invalid(code, phase, nil, message), do: {:error, Error.new(code, phase, message)}

  defp invalid(code, phase, field, message) do
    {:error, Error.new(code, phase, message, %{field: field})}
  end
end
