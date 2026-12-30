defmodule WotexLabWorkbench.CheckRunnerTest do
  @moduledoc false

  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  alias WotexLabWorkbench.CheckRunner

  test "the host's locked Gun rejects invalid headers before sending" do
    for value <- ["value\r\ninvalid: true", "value\ninvalid: true"] do
      error = assert_raise ErlangError, fn -> :gun.get(self(), "/", [{"x-check", value}]) end
      assert {:invalid_request_header, "x-check", _} = error.original
      refute_received {:"$gen_cast", _}
    end
  end

  test "an audit with findings becomes a warning" do
    output =
      capture_io(fn ->
        assert audit("echo CVE-2026-1; echo 'Vulnerabilities found!'; exit 1") == :ok
      end)

    assert output =~ "CVE-2026-1\nVulnerabilities found!\n"
    assert output =~ "::warning title=Dependency advisory::mix_audit: CVE-2026-1."
  end

  test "a clean audit prints no warning" do
    output = capture_io(fn -> assert audit("echo 'No vulnerabilities found.'") == :ok end)
    assert output == "No vulnerabilities found.\n"
  end

  test "an audit that fails without a finding still fails the gate" do
    capture_io(fn ->
      assert_raise Mix.Error, "mix_audit failed with exit status 3", fn ->
        audit("echo 'registry unavailable'; exit 3")
      end
    end)
  end

  defp audit(script),
    do: CheckRunner.audit(:mix_audit, "sh", ["-c", script], stderr_to_stdout: true)
end
