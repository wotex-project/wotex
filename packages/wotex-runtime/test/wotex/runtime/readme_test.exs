defmodule Wotex.Runtime.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: true

  @readme Path.expand("../../../README.md", __DIR__)

  # The examples build on each other, so they run as one script.
  test "the README examples work from the transport to the exposed Thing" do
    examples =
      ~r/```elixir\n(.*?)```/s
      |> Regex.scan(File.read!(@readme), capture: :all_but_first)
      |> List.flatten()
      |> Enum.reject(&(&1 =~ "def deps"))

    assert length(examples) == 4

    {_, binding} =
      examples
      |> Enum.join("\n")
      |> String.replace("MyApp", inspect(__MODULE__))
      |> Code.eval_string()

    assert %{payload: 21.5, request_id: "read-1", status: :ok} = binding[:result]
    refute Process.alive?(binding[:supervisor])
  end
end
