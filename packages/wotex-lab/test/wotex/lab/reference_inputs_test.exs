Code.require_file("../../../bin/support/reference_inputs.exs", __DIR__)

defmodule Wotex.Lab.ReferenceInputsTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Lab.Check.ReferenceInputs

  @inputs ~w(lib/example.ex test/example_test.exs config/config.exs
             priv/documentation/cohort.json priv/cookbooks/example.livemd priv/fixtures/example.json
             priv/models/example.maude priv/conformance/profile.json
             priv/conformance/native/Cargo.lock priv/conformance/native/src/main.rs
             priv/conformance/native/src/bin/reference_runner.rs
             priv/conformance/native/tests/lifecycle.rs priv/conformance/native/probes/probe.rs
             priv/provenance/source-index.json priv/provenance/source-cohort.json
             priv/provenance/WLB.05-evidence.json
             bin/check_archive_consumer.exs bin/support/reference_storybook.exs bin/support/workbench_browser.exs bin/build_artifacts.exs bin/check_distribution.exs
             bin/generate_api_surface.exs bin/generate_compatibility_review.exs
             bin/check_reference_consumer.exs bin/check_source_cohort.exs
             bin/check_workbench_archive.exs bin/check_oci_source.exs bin/check_oci_runtime.exs
             bin/support/oci_runtime.exs
             bin/support/archive_repository.exs bin/support/child_environment.exs
             bin/support/guest_console.exs bin/support/nerves_guest.exs bin/support/nerves_board.exs
             bin/support/firmware_runtime.exs bin/support/nerves_firmware.exs
             bin/generate_typescript_client.exs bin/support/typescript_client.exs bin/support/client_archive.exs
             bin/check_control_client.exs bin/support/control_client.mts
             clients/typescript/LICENSE clients/typescript/README.md clients/typescript/package.json
             clients/typescript/src/index.ts clients/typescript/dist/index.js
             clients/typescript/dist/index.d.ts clients/typescript/test/client.test.mjs
             bin/support/compatibility_review.exs
             bin/support/distribution.exs bin/support/renderer_sources.exs
             bin/support/reference_inputs.exs bin/support/reference_runner.exs bin/support/reference_services.exs
             bin/support/source_archive.exs
             bin/support/reference_summary.exs
             bin/support/work_directory.exs .check.exs .formatter.exs mix.exs mix.lock
             README.md LICENSE NOTICE CHANGELOG.md SECURITY.md CONTRIBUTING.md)

  @tag :tmp_dir
  test "changed, removed and added source resources invalidate the reference digest", %{
    tmp_dir: root
  } do
    for relative <- @inputs, do: put_file(root, relative, "initial")
    assert {:ok, original} = ReferenceInputs.digest(root)

    assert Enum.sort(ReferenceInputs.files(root)) ==
             Enum.sort(Enum.map(@inputs, &Path.join(root, &1)))

    for relative <- @inputs do
      put_file(root, relative, "changed")
      refute ReferenceInputs.digest(root) == {:ok, original}, relative
      File.rm!(Path.join(root, relative))
      refute ReferenceInputs.digest(root) == {:ok, original}, relative
      put_file(root, relative, "initial")
      assert ReferenceInputs.digest(root) == {:ok, original}
    end

    put_file(root, "priv/cookbooks/new-example.livemd", "new")
    refute ReferenceInputs.digest(root) == {:ok, original}
  end

  @tag :tmp_dir
  test "generated artifacts and previous attempts do not become source inputs", %{tmp_dir: root} do
    put_file(root, "lib/example.ex", "source")
    assert {:ok, original} = ReferenceInputs.digest(root)

    for relative <- ~w(_build/test/module.beam deps/example/lib/module.ex
                       priv/plts/dialyxir.plt priv/conformance/native/target/release/helper
                       .archive-check.reference-previous/evidence.json
                       docs/specs/catalogue.yaml docs/tasks/local/progress.md) do
      put_file(root, relative, "generated")
    end

    assert ReferenceInputs.digest(root) == {:ok, original}
  end

  @tag :tmp_dir
  test "the audit helper stays in the test workspace and keeps its identity", %{tmp_dir: root} do
    helper = "tooling/advisory-warning.sh"
    work = Path.join(root, "attempt")
    File.mkdir!(work)
    assert {:error, :invalid_audit_script} = ReferenceInputs.audit_digest(root)
    put_file(root, helper, "original")
    source = Path.join(root, helper)
    assert {:error, :invalid_audit_script} = ReferenceInputs.audit_digest(root)
    File.chmod!(source, 0o755)
    assert {:ok, digest} = ReferenceInputs.audit_digest(root)
    assert :ok = ReferenceInputs.stage_audit(root, work, digest)
    assert {:ok, ^digest} = ReferenceInputs.audit_digest(work)
    refute source in ReferenceInputs.files(root)
    refute Path.join(work, helper) in ReferenceInputs.files(work)

    put_file(work, helper, "changed")
    refute ReferenceInputs.audit_digest(work) == {:ok, digest}
    assert {:ok, ^digest} = ReferenceInputs.audit_digest(root)
    assert {:error, :invalid_audit_script} = ReferenceInputs.stage_audit(root, work, digest)
    assert File.read!(Path.join(work, helper)) == "changed"

    put_file(root, helper, "changed")
    second = Path.join(root, "second")
    File.mkdir!(second)
    assert {:error, :invalid_audit_script} = ReferenceInputs.stage_audit(root, second, digest)
    refute File.exists?(Path.join(second, helper))
    File.rm!(source)
    File.ln_s!(Path.join(work, helper), source)
    assert {:error, :invalid_audit_script} = ReferenceInputs.audit_digest(root)
  end

  defp put_file(root, relative, content) do
    path = Path.join(root, relative)
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, content)
  end
end
