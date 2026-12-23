defmodule WotexContinuum.RequirementTest do
  @moduledoc false

  # `Version` prints its warnings to the standard error output, which is shared.
  use ExUnit.Case, async: false
  use ExUnitProperties

  import ExUnit.CaptureIO

  alias WotexContinuum.{Compatibility, Requirement}

  @versions ~w(1.0.0 1.0.1 1.2.0-rc.1 1.2.0 2.0.0)
  @operators ["", "!=", "!", "! ", "!= ", "==", ">= ", "<", "~> ", "> ", "<="]

  property "every requirement means the same as for Version" do
    comparison =
      bind(member_of(@operators), fn operator ->
        map(member_of(@versions), &(operator <> &1))
      end)

    joined =
      bind(list_of(comparison, min_length: 1, max_length: 5), fn comparisons ->
        map(list_of(member_of([" and ", " or "]), length: length(comparisons)), fn joins ->
          drop_join(Enum.join(Enum.zip_with(comparisons, joins, &(&1 <> &2))))
        end)
      end)

    capture_io(:stderr, fn ->
      check all(requirement <- joined, version <- member_of(@versions), max_runs: 500) do
        assert Requirement.valid?(requirement)
        parsed = Version.parse!(version)

        assert Requirement.match?(parsed, requirement) == Version.match?(parsed, requirement),
               "#{version} and #{inspect(requirement)}"
      end
    end)
  end

  property "text is a requirement exactly when Version can read it" do
    piece = member_of(@versions ++ @operators ++ [" ", " and ", " or ", "and", "=", "1.0", "x"])

    capture_io(:stderr, fn ->
      check all(pieces <- list_of(piece, max_length: 6), max_runs: 1_000) do
        text = Enum.join(pieces)

        assert Requirement.valid?(text) == (Version.parse_requirement(text) != :error),
               inspect(text)
      end
    end)
  end

  test "a declaration with `!=` works and prints nothing" do
    printed =
      capture_io(:stderr, fn ->
        assert {:ok, declaration} =
                 Compatibility.from_map(%{
                   "kind" => "compatibility",
                   "schema_version" => "2.0.0",
                   "schema_requirement" => "~> 2.0 and != 2.1.0"
                 })

        assert Compatibility.evaluate(declaration, "2.0.0", []) == :ok

        assert {:error, [%{type: :schema, actual: "2.1.0"}]} =
                 Compatibility.evaluate(declaration, "2.1.0", [])
      end)

    assert printed == ""
  end

  defp drop_join(text), do: String.replace(text, ~r/ (and|or) $/, "")
end
