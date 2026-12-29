defmodule Wotex.Workspace.AdvisoryWarningTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Workspace

  @moduletag :tmp_dir

  @findings %{
    "mix_audit" => "ID: GHSA-aaaa-bbbb-cccc\nCVE: CVE-2026-10\n\e[31mVulnerabilities found!\e[0m\n",
    "deps_audit" => "CVE: CVE-2026-10\nVulnerabilities found!\n",
    "hex_audit" => "CVE-2026-11\nFound packages with security advisories\n",
    "cargo_audit" => "ID: RUSTSEC-2026-0001\nerror: 1 vulnerability found!\n",
    "pip_audit" => "Found 2 known vulnerabilities in 1 package\npkg 1.0 PYSEC-2026-7 1.1\n",
    "native_audit" => "open62541 1.5.10 abcd: 1 advisories CVE-2026-12\n"
  }

  @clean %{
    "mix_audit" => "No vulnerabilities found.\n",
    "deps_audit" => "No vulnerabilities found.\n",
    "hex_audit" => "No retired or security advisory packages found\n",
    "cargo_audit" => "error: couldn't fetch advisory database\n",
    "pip_audit" => "No known vulnerabilities found\n",
    "native_audit" => "open62541 1.5.10 abcd: 0 advisories\n"
  }

  setup %{tmp_dir: tmp} do
    workflow = YamlElixir.read_from_file!(Path.join(Workspace.root(), ".github/workflows/ci.yml"))
    tools = Path.join(tmp, "tools")
    File.mkdir_p!(tools)
    %{tmp: tmp, tools: tools, workflow: workflow}
  end

  test "each audit's findings become one warning that names them", context do
    identifiers = %{
      "mix_audit" => "CVE-2026-10 GHSA-aaaa-bbbb-cccc",
      "deps_audit" => "CVE-2026-10",
      "hex_audit" => "CVE-2026-11",
      "cargo_audit" => "RUSTSEC-2026-0001",
      "pip_audit" => "PYSEC-2026-7",
      "native_audit" => "CVE-2026-12"
    }

    for {audit, output} <- @findings do
      assert {report, 0} = warning(context, audit, output)
      assert report =~ ~r/\A::warning title=Dependency advisory::[^\n]+\n\z/
      assert report =~ "::#{audit}: #{identifiers[audit]}. "
    end

    for output <- ["Found retired packages\n", "Found retired packages\n::error::forged\n"] do
      assert {report, 0} = warning(context, "hex_audit", output)
      assert report =~ "hex_audit: no identifier"
      refute report =~ "forged"
    end
  end

  test "an audit without a finding stays a failure", context do
    for {audit, output} <- @clean do
      assert {_, 1} = warning(context, audit, output)
      assert {_, 1} = warning(context, audit, "")
    end

    assert {_, 2} = warning(context, "interop", "Vulnerabilities found!\n")
  end

  test "the package gate leaves its two audits to the step that warns", context do
    steps = context.workflow["jobs"]["check"]["steps"]
    gate = Enum.find_index(steps, &(&1["name"] == "Package gate"))
    audits = Enum.find_index(steps, &(&1["name"] == "Dependency advisories"))
    assert audits > gate
    assert Enum.at(steps, gate)["run"] =~ "--except mix_audit --except hex_audit"
    script = Enum.at(steps, audits)["run"]

    # The fixture Mix prints the file named after the selected audit.
    executable(context, "mix", ~S"""
    if [ "$1 $2 $3" != "check --no-retry --only" ]; then exit 9; fi
    cat "$FIXTURE/$4"
    [ ! -e "$FIXTURE/$4.failed" ]
    """)

    outputs(context, @clean)
    assert {output, 0} = step(context, script)
    refute output =~ "::warning"

    File.write!(Path.join(context.tmp, "mix_audit"), @findings["mix_audit"])
    File.touch!(Path.join(context.tmp, "mix_audit.failed"))
    assert {output, 0} = step(context, script)
    assert output =~ "::warning title=Dependency advisory::mix_audit: CVE-2026-10"
    assert output =~ "No retired or security advisory packages found"

    File.write!(Path.join(context.tmp, "hex_audit"), "** (Mix) registry unavailable\n")
    File.touch!(Path.join(context.tmp, "hex_audit.failed"))
    assert {output, 1} = step(context, script)
    assert output =~ "hex_audit failed without reporting a finding"
  end

  test "only audit findings are tolerated in the recorded software lanes", context do
    script =
      context.workflow["jobs"]["native"]["steps"]
      |> Enum.find(&(&1["name"] == "Software profile"))
      |> Map.fetch!("run")
      |> String.replace("${{ matrix.package }}", "example")

    executable(context, "yq", "echo example.opcua.software.run")

    executable(context, "mix", ~S"""
    case "$1" in
      hex.build | *.build) exit 0 ;;
      *.software.run) [ ! -e "$FIXTURE/failed" ] ;;
      *) exit 9 ;;
    esac
    """)

    workspace = Path.join(context.tmp, "software-example")
    File.mkdir_p!(Path.join(workspace, "logs"))
    packages = Path.join(context.tmp, "packages")
    for name <- ~w(example wotex wotex-runtime), do: File.mkdir_p!(Path.join(packages, name))
    package = Path.join(packages, "example")
    File.ln_s!(Path.join(Workspace.root(), "tooling"), Path.join(context.tmp, "tooling"))
    run = fn -> step(context, script, package) end

    assert {_, 0} = run.()

    File.touch!(Path.join(context.tmp, "failed"))
    assert {_, status} = run.()
    assert status != 0

    for {name, output} <- @findings,
        do: File.write!(Path.join(workspace, "logs/#{name}.log"), output)

    record(workspace, %{"interop" => 0, "native_audit" => 1, "cargo_audit" => 1})
    assert {output, 0} = run.()
    assert output =~ "::warning title=Dependency advisory::native_audit: CVE-2026-12"
    assert output =~ "::warning title=Dependency advisory::cargo_audit: RUSTSEC-2026-0001"

    for lanes <- [
          %{"interop" => 1, "native_audit" => 1},
          %{"native_audit" => 1, "sanitizer_ctest" => 8},
          %{"interop" => 0, "native_audit" => 0}
        ] do
      record(workspace, lanes)
      assert {_, status} = run.()
      assert status != 0
    end

    File.write!(Path.join(workspace, "logs/native_audit.log"), "curl: (28) timed out\n")
    record(workspace, %{"interop" => 0, "native_audit" => 1})
    assert {output, 1} = run.()
    assert output =~ "native_audit failed without reporting a finding"
  end

  defp warning(context, audit, output) do
    log = Path.join(context.tmp, "audit.log")
    File.write!(log, output)
    script = Path.join(Workspace.root(), "tooling/advisory-warning.sh")
    System.cmd(script, [audit, log], env: [], stderr_to_stdout: true)
  end

  defp record(workspace, lanes) do
    lanes = Map.new(lanes, fn {name, status} -> {name, %{"exit_status" => status}} end)
    File.write!(Path.join(workspace, "software-run.json"), Jason.encode!(%{"lanes" => lanes}))
  end

  defp outputs(context, outputs),
    do: for({name, output} <- outputs, do: File.write!(Path.join(context.tmp, name), output))

  defp executable(context, name, body) do
    path = Path.join(context.tools, name)
    File.write!(path, "#!/bin/bash\n" <> body)
    File.chmod!(path, 0o700)
  end

  defp step(context, script, directory \\ nil) do
    System.cmd("bash", ["-c", script],
      cd: directory || context.tmp,
      env: [
        {"PATH", context.tools <> ":" <> System.fetch_env!("PATH")},
        {"FIXTURE", context.tmp},
        {"RUNNER_TEMP", context.tmp},
        {"GITHUB_WORKSPACE", Workspace.root()}
      ],
      stderr_to_stdout: true
    )
  end
end
