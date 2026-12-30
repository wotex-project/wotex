defmodule Mix.Tasks.Wotex.PkgTest do
  @moduledoc false

  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Wotex.Pkg

  test "passes every argument after the name through" do
    assert Pkg.parse_args(~w(wotex-coap test test/a_test.exs --seed 0)) ==
             {"wotex-coap", ~w(test test/a_test.exs --seed 0)}

    assert Pkg.parse_args(~w(wotex --version)) == {"wotex", ~w(--version)}
  end

  test "requires a name and a task and rejects a switch as the name" do
    assert_raise Mix.Error, ~r/usage: mix pkg NAME TASK/, fn -> Pkg.parse_args(~w(wotex)) end
    assert_raise Mix.Error, ~r/usage: mix pkg NAME TASK/, fn -> Pkg.parse_args([]) end
    assert_raise Mix.Error, ~r/usage: mix pkg NAME TASK/, fn -> Pkg.parse_args(~w(--all test)) end
  end

  test "the child status survives and its arguments stay out of wrapper output" do
    command = ~w(wotex run --no-start --no-compile --no-deps-check -e)
    script = ~S|IO.puts("probe-only"); System.halt(7)|

    diagnostic =
      capture_io(:stderr, fn ->
        output =
          capture_io(fn ->
            assert catch_exit(Pkg.run(command ++ [script, "private-argument"])) == {:shutdown, 7}
          end)

        assert output == "probe-only\n"
      end)

    assert diagnostic =~ "exited with 7"
    refute diagnostic =~ "private-argument"
    refute diagnostic =~ "System.halt"
  end
end
