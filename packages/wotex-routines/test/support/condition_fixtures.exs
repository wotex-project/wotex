Code.require_file("continuation_fixtures.exs", __DIR__)

defmodule Wotex.Routines.Test.ConditionFixtures do
  @moduledoc false

  alias Wotex.Routines.Test.ContinuationFixtures, as: F

  @spec vector() :: map()
  def vector do
    :wotex_routines
    |> :code.priv_dir()
    |> List.to_string()
    |> Path.join("vectors/wro-04-condition-prefix.json")
    |> File.read!()
    |> JSON.decode!()
  end

  @spec example(boolean(), 1 | 2, String.t(), integer()) :: map()
  def example(literal, grammar, op \\ "gt", value \\ 2000) do
    c =
      F.fixture(sensor: true)
      |> F.compile(%{
        "condition" => %{"op" => op, "binding" => "sensor", "value" => value},
        "steps" => F.effect("apply", literal)
      })

    case grammar do
      1 ->
        c

      2 ->
        %{
          c
          | time:
              Map.merge(c.time, %{"format" => "wotex.routines.time@2", "utc_generation" => "utc:1"})
        }
    end
  end

  @spec frames(map(), list()) :: [map()]
  def frames(c, edges) do
    edges
    |> Enum.with_index(1)
    |> Enum.map(fn {edge, index} -> frame(c, edge["event"], index) end)
  end

  @spec frame(map(), String.t(), pos_integer()) :: map()
  def frame(c, label, index) do
    [kind | suffix] = String.split(label, "-")
    value = observation(c.source["condition"], suffix)
    sample = F.sample(c, index, c.time["elapsed_ms"], value || 0)
    snapshot = if value, do: sample.snapshot, else: c.snapshot
    event = %{c.event | "kind" => kind}
    %{"event" => event, "snapshot" => %{snapshot | "id" => "snapshot:#{index}"}, "time" => c.time}
  end

  defp observation(_, []), do: nil
  defp observation(_, ["unknown"]), do: nil
  defp observation(%{"op" => "eq", "value" => v}, ["unmet"]), do: v + 1
  defp observation(%{"value" => v}, ["unmet"]), do: v
  defp observation(%{"op" => "gt", "value" => v}, ["met"]), do: v + 1
  defp observation(%{"op" => "lt", "value" => v}, ["met"]), do: v - 1
  defp observation(%{"op" => "eq", "value" => v}, ["met"]), do: v
end
