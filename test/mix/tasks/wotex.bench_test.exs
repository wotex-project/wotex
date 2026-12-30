defmodule Mix.Tasks.Wotex.BenchTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Mix.Tasks.Wotex.Bench
  alias WotexWorkspace.Fixtures

  test "takes the selection switches" do
    assert Bench.parse_args(~w(--package wotex --base main)) == [package: "wotex", base: "main"]
    assert Bench.parse_args(~w(--all)) == [all: true]
    opts = Bench.parse_args(~w(--all --list --topic values --topic codec))
    assert opts[:all] and opts[:list]
    assert Keyword.get_values(opts, :topic) == ["values", "codec"]
    assert_raise Mix.Error, fn -> Bench.parse_args(~w(--topic)) end
    assert_raise Mix.Error, fn -> Bench.parse_args(~w(--fix)) end
    assert_raise Mix.Error, ~r/unexpected arguments: x/, fn -> Bench.parse_args(~w(x)) end
  end

  test "finds the benchmark scripts of a package, sorted and relative to it" do
    root = Fixtures.tmp_dir("bench")
    assert Bench.scripts(root) == []

    Fixtures.write!(root, "bench/values_bench.exs", "")
    Fixtures.write!(root, "bench/codec_bench.exs", "")
    Fixtures.write!(root, "bench/support.exs", "")
    Fixtures.write!(root, "bench/output/codec.md", "")
    Fixtures.write!(root, "bench/directory_bench.exs/helper.exs", "")

    assert Bench.scripts(root) == ["bench/codec_bench.exs", "bench/values_bench.exs"]
  end

  test "runs each script with mix run in the dev environment" do
    assert Bench.steps(["bench/codec_bench.exs", "bench/values_bench.exs"]) == [
             {"codec", ["run", "bench/codec_bench.exs"], [mix_env: "dev"]},
             {"values", ["run", "bench/values_bench.exs"], [mix_env: "dev"]}
           ]
  end

  test "topic selection is exact and preserves script order across packages" do
    scripts = [
      {"a", ["bench/codec_bench.exs", "bench/values_bench.exs"]},
      {"b", ["bench/codec_bench.exs"]},
      {"c", ["bench/codec_extra_bench.exs"]}
    ]

    assert Bench.select(scripts, []) == {:ok, scripts}
    assert Bench.select(scripts, ~w(values codec values)) == {:ok, Enum.take(scripts, 2)}

    assert Bench.select(scripts, ["codec"]) ==
             {:ok, [{"a", ["bench/codec_bench.exs"]}, {"b", ["bench/codec_bench.exs"]}]}

    for bad <- ["co*", "codec_bench.exs", "bench/codec", "../codec", "Codec", ""] do
      assert {:error, reason} = Bench.select(scripts, ["values", bad])
      assert reason =~ inspect(bad)
    end
  end

  test "listing identifies a script without running its package" do
    output =
      ExUnit.CaptureIO.capture_io(fn ->
        assert :ok = Bench.run(~w(--package wotex-zigbee --topic zcl --list))
      end)

    assert output == "wotex-zigbee\tzcl\tbench/zcl_bench.exs\n"
  end
end
