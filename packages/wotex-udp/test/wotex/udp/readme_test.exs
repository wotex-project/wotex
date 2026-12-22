defmodule Wotex.UDP.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.UDP.Config

  @readme Path.expand("../../../README.md", __DIR__)

  test "the README examples run in order" do
    {_, binding} =
      ~r/```elixir\n(.*?)```/s
      |> Regex.scan(File.read!(@readme), capture: :all_but_first)
      |> List.flatten()
      |> Enum.reject(&(&1 =~ "def deps"))
      |> Enum.join("\n")
      |> Code.eval_string()

    assert binding[:config].multicast
    assert :ok = Supervisor.stop(binding[:supervisor])
  end

  test "the README lists the real defaults" do
    config = struct(Config)

    rows =
      Regex.scan(~r/^\| `(max_[a-z_]+)` \| ([\d,]+) \|/m, File.read!(@readme),
        capture: :all_but_first
      )

    assert length(rows) == 5

    for [option, default] <- rows do
      expected = String.to_integer(String.replace(default, ",", ""))
      assert Map.fetch!(config, String.to_existing_atom(option)) == expected, option
    end
  end
end
