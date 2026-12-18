Code.require_file("../../../bin/support/renderer_sources.exs", __DIR__)

defmodule Wotex.Lab.RendererSourcesTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Lab.Check.{ArchiveRepository, RendererSources}

  @host Path.expand("../../../hosts/workbench", __DIR__)

  @moduletag :tmp_dir

  setup %{tmp_dir: stage} do
    for name <- ~w(mix.exs mix.lock) do
      File.cp!(Path.join(@host, name), Path.join(stage, name))
    end

    %{project: Path.join(stage, "mix.exs"), lock: Path.join(stage, "mix.lock")}
  end

  test "published renderer pins survive staging and inherited candidates are cleared", c do
    project = File.read!(c.project)
    lock = File.read!(c.lock)
    assert {:ok, []} = RendererSources.select([])
    assert RendererSources.arguments([]) == []

    assert RendererSources.environment([]) == [
             {"DOC_SHELL_CANDIDATE", nil},
             {"PHOENIX_ASSETS_CANDIDATE", nil}
           ]

    assert :ok = RendererSources.stage!(c.tmp_dir, [])
    assert File.read!(c.project) == project
    assert File.read!(c.lock) == lock
    packages = ArchiveRepository.read_lock!(c.lock)
    assert {:hex, :doc_shell, "1.0.0", _, _, _, "hexpm", _} = packages.doc_shell
    assert {:hex, :phoenix_assets, "2.0.1", _, _, deps, "hexpm", _} = packages.phoenix_assets
    assert {:doc_shell, range, _} = List.keyfind(deps, :doc_shell, 0)
    assert Version.match?("1.0.0", range)
  end

  test "a partial or unavailable source pair fails before staging", c do
    for options <- [
          [doc_shell_source: c.tmp_dir],
          [phoenix_assets_source: c.tmp_dir],
          [doc_shell_source: "", phoenix_assets_source: c.tmp_dir],
          [doc_shell_source: c.tmp_dir, phoenix_assets_source: Path.join(c.tmp_dir, "missing")]
        ] do
      assert {:error, reason} = RendererSources.select(options)
      assert reason =~ "--"
    end
  end

  test "explicit candidates replace only the two renderer dependencies in the copied host", c do
    doc_shell = Path.join(c.tmp_dir, "doc_shell")
    File.mkdir!(doc_shell)
    File.write!(Path.join(doc_shell, "mix.exs"), "")

    assert {:ok, sources} =
             RendererSources.select(doc_shell_source: doc_shell, phoenix_assets_source: c.tmp_dir)

    assert RendererSources.arguments(sources) == [
             "--doc-shell-source",
             doc_shell,
             "--phoenix-assets-source",
             c.tmp_dir
           ]

    assert RendererSources.environment(sources) == [
             {"DOC_SHELL_CANDIDATE", doc_shell},
             {"PHOENIX_ASSETS_CANDIDATE", c.tmp_dir}
           ]

    before = ArchiveRepository.read_lock!(c.lock)

    assert :ok =
             RendererSources.stage!(c.tmp_dir, [
               %{name: "doc_shell", version: "1.0.9"},
               %{name: "phoenix_assets", version: "2.0.9"}
             ])

    assert ArchiveRepository.read_lock!(c.lock) === Map.drop(before, [:doc_shell, :phoenix_assets])
    project = File.read!(c.project)
    assert project =~ ~s({:doc_shell, "== 1.0.9"})
    assert project =~ ~s({:phoenix_assets, "== 2.0.9"})
    refute project =~ ~s({:doc_shell, "== 1.0.0"})
    refute project =~ ~s({:phoenix_assets, "== 2.0.1"})
  end
end
