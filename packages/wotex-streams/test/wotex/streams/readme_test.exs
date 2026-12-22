defmodule Wotex.Streams.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: true

  @readme Path.expand("../../../README.md", __DIR__)

  test "the README reads one packet through a supervised session" do
    {_, binding} =
      ~r/```elixir\n(.*?)```/s
      |> Regex.scan(File.read!(@readme), capture: :all_but_first)
      |> List.flatten()
      |> Enum.reject(&(&1 =~ "def deps"))
      |> Enum.join("\n")
      |> Code.eval_string()

    assert binding[:frame]["sequence"] == "1"
    assert binding[:frame]["source_ticks"] == "960"
    assert :ok = DynamicSupervisor.stop(binding[:supervisor])
  end
end
