defmodule Wotex.Directory.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: true
  # Credo's PassAsyncInTestCases check crashes on a multi-module `use` without options.
  use Wotex.Directory.{RepositoryContract, PublicOperationContract, ReferenceConsumerContract},
      []

  alias Wotex.Directory.TestIdentifier

  @readme Path.expand("../../../README.md", __DIR__)
  @repository Module.concat(__MODULE__, MemoryRepository)

  setup_all do
    {modules, examples} =
      ~r/```elixir\n(.*?)```/s
      |> Regex.scan(File.read!(@readme), capture: :all_but_first)
      |> List.flatten()
      |> Enum.reject(&(&1 =~ "def deps"))
      |> Enum.map(&String.replace(&1, "MyApp", inspect(__MODULE__)))
      |> Enum.split_with(&(&1 =~ "defmodule"))

    Enum.each(modules, &Code.eval_string/1)
    %{examples: Enum.join(examples, "\n")}
  end

  # The example repository must follow the same rules as any other storage.
  setup do
    repository = start_supervised!({Agent, fn -> %{} end})
    identifiers = List.duplicate("urn:example:anonymous", 4)

    identifier =
      start_supervised!(%{id: :identifier, start: {TestIdentifier, :start_link, [identifiers]}})

    fixture = %{
      repository: {@repository, repository},
      scope: :scope_a,
      other_scope: :scope_b,
      identifier: identifier,
      generation: &String.to_integer/1
    }

    %{repository_fixture: fixture}
  end

  test "the README examples run in order", %{examples: examples} do
    {_, binding} = Code.eval_string(examples)

    assert [%{identifier: "urn:example:lamp"}] = binding[:first].entries
    assert [%{identifier: "urn:example:pump"}] = binding[:second].entries
    assert binding[:second].next_cursor == nil
    assert binding[:changed].status == :patched
  end
end
