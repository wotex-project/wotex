defmodule Wotex.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: true

  @readme Path.expand("../../README.md", __DIR__)

  test "the README examples run in order" do
    {_, binding} =
      ~r/```elixir\n(.*?)```/s
      |> Regex.scan(File.read!(@readme), capture: :all_but_first)
      |> List.flatten()
      |> Enum.reject(&(&1 =~ "def deps"))
      |> Enum.join("\n")
      |> Code.eval_string()

    assert {:error, _} = Wotex.ThingDescription.encode(binding[:changed], :source)
  end
end
