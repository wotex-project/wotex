Code.require_file("../../support/continuation_fixtures.exs", __DIR__)

defmodule Wotex.Routines.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.Test.ContinuationFixtures, as: F

  doctest Wotex.Routines

  @readme Path.expand("../../../README.md", __DIR__)

  test "the README routine proposes the fan only when the room passes 26 degrees" do
    [compile, advance] = examples()
    c = F.fixture(sensor: true)
    {program, source} = compile(compile, c)
    c = F.compile(c, source)
    assert c.program == program

    # The first report is already hot, and still only sets the baseline.
    reports = [2700, 2200, 2550, 2650, 2650]

    {counts, _} =
      reports
      |> Enum.with_index(1)
      |> Enum.map_reduce(nil, fn {value, sequence}, edge ->
        binding = evaluate(advance, F.sample(c, sequence, sequence * 100, value), edge)
        {binding[:proposals], binding[:edge]}
      end)

    assert [[], [], [], [proposal], []] = counts
    assert %{"input" => true, "binding" => "actuator"} = proposal
  end

  defp compile(code, c) do
    binding = [context: c.context, profile: c.profile, limits: c.limits]
    {_, binding} = Code.eval_string(code, binding)
    {binding[:program], binding[:source]}
  end

  defp evaluate(code, c, edge) do
    keys = [:program, :event, :snapshot, :time, :profile, :limits]
    {_, binding} = Code.eval_string(code, [{:edge, edge} | Keyword.new(Map.take(c, keys))])
    binding
  end

  defp examples do
    ~r/```elixir\n(.*?)```/s
    |> Regex.scan(File.read!(@readme), capture: :all_but_first)
    |> List.flatten()
  end
end
