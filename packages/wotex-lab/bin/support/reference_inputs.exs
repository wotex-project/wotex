defmodule Wotex.Lab.Check.ReferenceInputs do
  @moduledoc false

  alias Wotex.Lab.Evidence.Digest

  # Include executable notebooks and provenance records as well as
  # Elixir/test/native source. Documentation lives outside the package and is
  # not a source input; build output, caches, PLTs and retained attempt
  # evidence are deliberately outside this source cohort.
  @patterns ~w(lib/**/* test/**/* config/**/* priv/fixtures/**/* priv/models/**/*
               priv/documentation/cohort.json priv/cookbooks/**/* priv/provenance/**/* priv/conformance/*
               priv/conformance/native/* priv/conformance/native/src/*.rs
               priv/conformance/native/src/bin/*.rs
               priv/conformance/native/tests/*.rs priv/conformance/native/probes/*.rs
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

  # The Workbench audit tests use one checkout-relative script. Keep it
  # outside both extracted projects and bind it separately in the record.
  @audit_script "tooling/advisory-warning.sh"

  @spec audit_digest(Path.t()) :: {:ok, String.t()} | {:error, :invalid_audit_script}
  def audit_digest(workspace) do
    script = Path.join(workspace, @audit_script)

    with {:ok, %File.Stat{type: :regular, mode: mode}} <- File.lstat(script),
         true <- Bitwise.band(mode, 0o111) != 0,
         {:ok, digest} <- Digest.file(script) do
      {:ok, digest}
    else
      _ -> {:error, :invalid_audit_script}
    end
  end

  @spec stage_audit(Path.t(), Path.t(), String.t()) :: :ok | {:error, :invalid_audit_script}
  def stage_audit(workspace, attempt, digest) do
    target = Path.join(attempt, @audit_script)

    with {:ok, ^digest} <- audit_digest(workspace),
         :ok <- File.mkdir(Path.dirname(target)),
         :ok <- File.cp(Path.join(workspace, @audit_script), target),
         {:ok, ^digest} <- audit_digest(attempt) do
      :ok
    else
      _ -> {:error, :invalid_audit_script}
    end
  end

  @spec digest(Path.t()) :: {:ok, String.t()} | {:error, File.posix()}
  def digest(root), do: Digest.tree(root, @patterns)

  @spec files(Path.t()) :: [Path.t()]
  def files(root) do
    @patterns
    |> Enum.flat_map(&Path.wildcard(Path.join(root, &1), match_dot: true))
    |> Enum.filter(&File.regular?/1)
    |> Enum.uniq()
    |> Enum.sort()
  end
end
