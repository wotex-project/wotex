defmodule Wotex.Profiles.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Profiles.Interpreter

  @readme Path.expand("../../README.md", __DIR__)

  test "the README example interprets a value, and its missing-value rule holds" do
    code =
      ~r/```elixir\n(.*?)```/s
      |> Regex.scan(File.read!(@readme), capture: :all_but_first)
      |> List.flatten()
      |> Enum.find(&(&1 =~ "Interpreter.project"))

    {_, binding} = Code.eval_string(code)
    assert binding[:proposal]["source_time"] == nil

    missing = put_in(binding[:report], ["value", "value"], "-1")

    assert {:ok, %{"normalized_value" => %{"type" => "null"}, "quality" => "invalid"}} =
             Interpreter.project(binding[:projection], missing, binding[:limits])
  end
end
