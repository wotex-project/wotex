defmodule Mix.Tasks.Wotex.Native.AdvisoriesTest do
  @moduledoc false

  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  alias Mix.Tasks.Wotex.Native.Advisories

  test "takes --offline and repeated native package selections" do
    assert Advisories.parse_args(~w(--offline)) == [offline: true]
    assert Advisories.parse_args([]) == []
    assert_raise Mix.Error, fn -> Advisories.parse_args(~w(--all)) end

    assert Advisories.parse_args(~w(--package wotex-lab --package wotex-coap --offline)) ==
             [package: "wotex-lab", package: "wotex-coap", offline: true]

    assert_raise Mix.Error, fn -> Advisories.parse_args(~w(--package missing)) end
    assert_raise Mix.Error, fn -> Advisories.parse_args(~w(--package wotex)) end
  end

  test "a package selection excludes unrelated upstream pins" do
    output = capture_io(fn -> Advisories.run(~w(--package wotex-lab --offline)) end)
    assert output =~ "offline: skipped 0 OSV query(ies)"
    refute output =~ "libcoap"

    all = capture_io(fn -> Advisories.run(~w(--offline)) end)
    assert all =~ "libcoap"
  end

  describe "advisory policy" do
    setup do
      pin = %{name: "sdk", version: "1.0", commit: "abcd", manifest: "sources.json"}
      finding = %{id: "CVE-2026-1", summary: "100% bad\n::error::forged"}

      %{
        affected: %{pin: pin, result: {:ok, [finding]}},
        reviewed: %{pin: pin, result: {:ok, [Map.put(finding, :review, %{})]}},
        failed: %{pin: pin, result: {:error, "query failed"}}
      }
    end

    test "only an unset variable or warn is accepted" do
      assert Advisories.parse_policy(nil) == :fail
      assert Advisories.parse_policy("warn") == :warn
      for value <- ["", "1"], do: assert_raise(Mix.Error, fn -> Advisories.parse_policy(value) end)
    end

    test "a finding fails by default and is printed under both policies", context do
      for {policy, annotate?} <- [fail: false, fail: true, warn: false] do
        output =
          capture_io(:stderr, fn ->
            refute capture_io(fn -> result(context.affected, policy, annotate?) end) =~ "::warning"
          end)

        assert output =~ "CVE-2026-1 100% bad"
      end

      capture_io(:stderr, fn ->
        assert result(context.affected, :fail, false) == :failed
        assert result(context.affected, :warn, false) == :ok
      end)
    end

    test "a warning in GitHub Actions stays one workflow command", context do
      capture_io(:stderr, fn ->
        output = capture_io(fn -> result(context.affected, :warn, true) end)

        assert output ==
                 "::warning title=Native source advisory::sdk 1.0 abcd (sources.json): " <>
                   "CVE-2026-1 100%25 bad%0A::error::forged\n"

        refute capture_io(fn -> result(context.reviewed, :warn, true) end) =~ "::warning"
      end)
    end

    test "a failed query fails under both policies", context do
      capture_io(:stderr, fn ->
        for policy <- [:fail, :warn], do: assert(result(context.failed, policy, true) == :failed)
      end)
    end
  end

  defp result(result, policy, annotate?) do
    Advisories.report([result], policy, annotate?)
  catch
    :exit, {:shutdown, 1} -> :failed
  end
end
