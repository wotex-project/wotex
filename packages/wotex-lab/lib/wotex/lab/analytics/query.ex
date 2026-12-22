defmodule Wotex.Lab.Analytics.Query do
  @moduledoc """
  Says what to summarise.

  You can choose one series or all, a range (including its ends) and how many rows to return, at most 100. `new/2` checks it
  before Explorer starts. An unknown series is an error.
  """

  alias Wotex.Lab.{Error, Options}

  @defaults %{series: nil, from: nil, to: nil, limit: 100}
  @type t :: %{
          series: String.t() | nil,
          from: number() | nil,
          to: number() | nil,
          limit: pos_integer()
        }

  @doc "Checks the options. `names` are the series that exist."
  @spec new(term(), [String.t()]) :: {:ok, t()} | {:error, Error.t()}
  def new(opts, names) do
    with :ok <- Options.validate(opts, Map.keys(@defaults)) do
      query = Map.merge(@defaults, Map.new(opts))

      if valid?(query, names),
        do: {:ok, query},
        else:
          {:error, Error.new(:invalid_analysis_query, :analytics, "query is outside its bounds")}
    end
  end

  defp valid?(query, names) do
    (is_nil(query.series) or query.series in names) and
      bound?(query.from) and bound?(query.to) and
      (is_nil(query.from) or is_nil(query.to) or query.from <= query.to) and
      is_integer(query.limit) and query.limit in 1..100
  end

  defp bound?(nil), do: true
  defp bound?(value), do: is_number(value) and abs(value) <= 1.0e100
end
