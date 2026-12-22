defmodule Wotex.Lab.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: true

  @readme Path.expand("../../../README.md", __DIR__)

  test "the README examples run in order" do
    {_, binding} =
      ~r/```elixir\n(.*?)```/s
      |> Regex.scan(File.read!(@readme), capture: :all_but_first)
      |> List.flatten()
      |> Enum.reject(&(&1 =~ "def deps"))
      |> Enum.join("\n")
      |> Code.eval_string()

    assert binding[:scenario].id == "thermal-nx"
    assert :ok = Supervisor.stop(binding[:supervisor])
  end

  test "every notebook that the README recommends exists" do
    [_, table] = String.split(File.read!(@readme), "| Notebook | You will |\n")
    [table, _] = String.split(table, "\n\n", parts: 2)
    names = List.flatten(Regex.scan(~r/^\| `([a-z-]+)`/m, table, capture: :all_but_first))
    assert length(names) == 5
    known = Enum.map(Wotex.Lab.Cookbook.list(), & &1.id)
    assert names -- known == []
  end
end
