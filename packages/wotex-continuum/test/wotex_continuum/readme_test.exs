defmodule WotexContinuum.ReadmeTest do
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

    assert binding[:received] == binding[:intent]
    assert binding[:result].status == :succeeded
  end

  test "errors point at the field, as the README says" do
    mode = %{deployment: :air_gapped, connectivity: :connected}

    assert {:error, %{path: "/context/mode" <> _}} =
             WotexContinuum.ActionIntent.from_map(%{
               intent_id: "intent-1",
               thing_id: "urn:example:pump-7",
               action_name: "setLevel",
               input: nil,
               requested_at: "2026-09-02T10:00:01Z",
               idempotency_key: "set-level-1",
               context: %{
                 execution_id: "run-1",
                 node_id: "edge-a",
                 mode: mode,
                 observed_at: "2026-09-02T10:00:00Z"
               }
             })
  end
end
