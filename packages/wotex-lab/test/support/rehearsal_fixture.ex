defmodule Wotex.Lab.Test.RehearsalFixture do
  @moduledoc false

  @spec plan() :: map()
  def plan do
    %{
      channels: %{
        "edge" => channel("sensor", :boolean),
        "lux" => channel("sensor", {:integer, 0, 100_000_000, "mlx"}),
        "button" => channel("remote", :boolean),
        "level" => channel("lamp", {:integer, 0, 100, "%"}),
        "energy" => channel("meter", {:counter, 0, 10_000_000, "mWh"})
      },
      rule: %{
        trigger: "edge",
        manual: "button",
        guards: [{"lux", :lt, 20_000}],
        action: "set-level",
        feedback: "level",
        desired: 65,
        hold_ms: 10_000,
        timeout_ms: 5_000
      }
    }
  end

  @spec sample(String.t(), term(), pos_integer(), non_neg_integer(), pos_integer()) :: tuple()
  def sample(id, value, sequence \\ 1, time \\ 0, generation \\ 1) do
    {:sample, id, generation, sequence, time, value}
  end

  @spec followed_by([tuple()], tuple()) :: [tuple()]
  def followed_by(trace, event), do: List.insert_at(trace, -1, event)

  @spec baseline() :: [tuple()]
  def baseline, do: [sample("edge", false), sample("lux", 19_999), sample("level", 0)]

  @spec edge() :: [tuple()]
  def edge, do: followed_by(baseline(), sample("edge", true, 2))

  defp channel(source, domain), do: %{source: source, domain: domain, max_age_ms: 15_000}
end
