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
               bin/generate_typescript_client.exs bin/support/typescript_client.exs bin/support/client_archive.exs
               bin/check_control_client.exs bin/support/control_client.mts
               clients/typescript/LICENSE clients/typescript/README.md clients/typescript/package.json
               clients/typescript/src/index.ts clients/typescript/dist/index.js
               clients/typescript/dist/index.d.ts clients/typescript/test/client.test.mjs
               bin/support/compatibility_review.exs
               bin/support/distribution.exs bin/support/renderer_sources.exs
               bin/support/reference_inputs.exs bin/support/reference_runner.exs
               bin/support/source_archive.exs
               bin/support/reference_summary.exs
               bin/support/work_directory.exs .check.exs .formatter.exs mix.exs mix.lock
               README.md LICENSE NOTICE CHANGELOG.md SECURITY.md CONTRIBUTING.md)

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
