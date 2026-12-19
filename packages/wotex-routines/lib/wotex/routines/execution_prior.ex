defmodule Wotex.Routines.ExecutionPrior do
  @moduledoc false

  alias Wotex.Routines.{Edge, Error, Limits, Run, Validation}

  @doc false
  @spec for_program(term(), map(), Limits.t()) :: {:ok, map()} | {:error, Error.t()}
  def for_program(input, program, limits) do
    with {:ok, data, _} <- Validation.admit(input, limits, nil),
         :ok <- Validation.fields(data, ~w(original busy edge)),
         {:ok, original} <- retained(data["original"], program, limits),
         {:ok, busy} <- retained(data["busy"], program, limits),
         {:ok, edge} <- retained_edge(data["edge"], program, limits),
         :ok <- coherent(original, busy) do
      {:ok, %{"original" => original, "busy" => busy, "edge" => edge}}
    end
  end

  defp coherent(nil, _), do: :ok
  defp coherent(_, nil), do: :ok

  defp coherent(original, busy) do
    if original["original"] != busy["original"] or original === busy,
      do: :ok,
      else: Error.refusal(:conflicting_retained_original)
  end

  defp retained(nil, _, _), do: {:ok, nil}
  defp retained(run, program, limits), do: Run.for_program(run, program, limits)
  defp retained_edge(nil, _, _), do: {:ok, nil}

  defp retained_edge(edge, program, limits),
    do: Edge.for_program(edge, program, limits)
end
