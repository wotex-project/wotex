Code.require_file("../../../bin/installed_joiner.exs", __DIR__)

defmodule Wotex.Thread.InstalledJoinerTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Thread.Check.InstalledJoiner
  alias Wotex.Thread.Software.Inputs

  @cases Jason.decode!(File.read!("test/support/joiner_cases.json"))

  test "WTH08-T6 remains an explicit option and requires a complete Linux run", %{test: name} do
    assert InstalledJoiner.prepare([]) == nil
    assert InstalledJoiner.exercise(nil, "/missing") == :ok

    for args <- [
          ["--commissioning"],
          ["--commissioning", "relative"],
          ["--commissioning", Path.join(System.tmp_dir!(), Atom.to_string(name))],
          ["--commissioning", "/tmp", "--force"]
        ] do
      assert {:violation, _} = catch_throw(InstalledJoiner.prepare(args))
    end
  end

  test "WTH08-T6 requires the same eight names in the driver and both inventories" do
    {:ok, lanes} = Inputs.inventory(File.cwd!())
    assert {:ok, required} = InstalledJoiner.inventory(lanes, @cases)
    assert length(required) == 8

    for vectors <- [tl(@cases), [hd(@cases) | @cases], [hd(@cases) | Enum.drop(@cases, -1)]] do
      assert :error = InstalledJoiner.inventory(lanes, vectors)
    end

    for lane <- ~w(normal sanitized) do
      changed = update_in(lanes, [lane, "required"], &(&1 -- [hd(required)]))
      assert :error = InstalledJoiner.inventory(changed, @cases)
    end
  end

  test "WTH08-T6 rejects absent, extra, repeated, incomplete and failed case evidence" do
    {:ok, lanes} = Inputs.inventory(File.cwd!())
    {:ok, required} = InstalledJoiner.inventory(lanes, @cases)
    lines = Enum.map(required, &line(&1, "passed"))
    assert InstalledJoiner.exact?(required, Enum.join(Enum.reverse(lines)))

    for evidence <- [
          [],
          tl(lines),
          ["not JSON\n" | lines],
          [line(%{"module" => "Other", "name" => "test additional"}, "passed") | lines],
          [hd(lines) | lines],
          [hd(lines) | Enum.drop(lines, -1)],
          [line(hd(required), "skipped") | tl(lines)],
          [line(hd(required), "failed") | tl(lines)]
        ] do
      refute InstalledJoiner.exact?(required, Enum.join(evidence))
    end
  end

  defp line(item, state), do: Jason.encode!(Map.put(item, "state", state)) <> "\n"
end
