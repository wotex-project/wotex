defmodule WotexLabWorkbench.Observability.Capture do
  @moduledoc """
  Takes one sample of all metrics.

  The text from PromEx does not say whether the counters started again or events were lost. The Lab keeps
  that separately, with the digest of the text it belongs to. If the two do not match, the sample is
  refused.
  """

  alias Wotex.Lab.Error
  alias Wotex.Lab.Metrics.{Exposition, Snapshot}
  alias WotexLabWorkbench.Observability.Store

  @promex WotexLabWorkbench.Observability.PromEx

  @doc "Captures this explicitly started host collector without self-HTTP."
  @spec sample() :: {:ok, Snapshot.t()} | {:error, Error.t()}
  def sample do
    with {:ok, store} <- store(),
         text when is_binary(text) <- PromEx.get_metrics(@promex),
         {:ok, receipt} <- Store.receipt(store, text),
         {:ok, parsed} <- Exposition.parse(text) do
      receipt
      |> Map.merge(%{source: :exposition, series: parsed.series})
      |> Snapshot.new()
    else
      {:error, _} = error -> error
      _ -> unavailable()
    end
  catch
    :exit, _ -> unavailable()
  end

  defp store do
    found =
      @promex
      |> Supervisor.which_children()
      |> Enum.find_value(fn
        {_, pid, :worker, [Store]} when is_pid(pid) -> {:ok, pid}
        _ -> nil
      end)

    case found do
      nil -> unavailable()
      found -> found
    end
  end

  defp unavailable,
    do: {:error, Error.new(:collector_unavailable, :metrics, "collector unavailable")}
end
