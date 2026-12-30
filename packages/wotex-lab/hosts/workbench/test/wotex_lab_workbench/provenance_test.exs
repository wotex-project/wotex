defmodule WotexLabWorkbench.ProvenanceTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Lab.Documentation
  alias Wotex.Lab.Evidence.Digest
  alias WotexLabWorkbench.Provenance
  alias WotexLabWorkbench.Provenance.Inputs

  test "specification digests cover the Lab specifications Wotex.Lab.Documentation locates" do
    expected =
      case Documentation.directory(Mix.Project.deps_paths()[:wotex_lab]) do
        {:ok, directory} ->
          directory
          |> Path.join("specs/WLB.*.md")
          |> Path.wildcard()
          |> Map.new(&{Path.basename(&1), Digest.file!(&1)})

        :error ->
          %{}
      end

    assert Provenance.specs() == expected
  end

  test "the compiled tree matches the sources and Mix watches every digested file" do
    root = Mix.Project.deps_paths()[:wotex_lab]

    assert Digest.tree(root, ["lib/**/*.ex", "mix.exs", "priv/**/*"]) ==
             {:ok, Provenance.source_tree_digest()}

    watched =
      Keyword.get_values(Provenance.__info__(:attributes), :external_resource) |> List.flatten()

    assert Inputs.scan(root).files -- watched == []
    refute Provenance.__mix_recompile__?()
  end

  @tag :tmp_dir
  test "new or removed source files change membership while build output does not", %{tmp_dir: temp} do
    # Keep the copied package two levels below the test directory.
    root = Path.join(temp, "packages/example")
    File.mkdir_p!(root)
    original = Inputs.scan(root)
    assert original.specs == []

    for path <- ~w(lib/example.ex priv/fixtures/sample.json docs/specs/WLB.01-example.md) do
      file = Path.join(root, path)
      File.mkdir_p!(Path.dirname(file))
      File.write!(file, "first")
      changed = Inputs.scan(root)
      assert changed.membership != original.membership
      assert changed.files == [file]
      File.write!(file, "second")
      assert Inputs.scan(root).membership == changed.membership
      File.rm!(file)
      assert Inputs.scan(root) == original
    end

    File.mkdir_p!(Path.join(root, "_build"))
    File.write!(Path.join(root, "_build/app"), "temporary output")
    assert Inputs.scan(root) == original
  end

  test "no host module builds a path into the documentation tree itself" do
    literal = ~r/"(?:\.\.?\/)*(?:[^"\/\n]+\/)*docs(?:\/[^"\n]*)?"/

    for path <- Path.wildcard(Path.expand("../../lib/**/*.ex", __DIR__)) do
      refute Regex.match?(literal, File.read!(path)),
             "#{path} reaches docs/ without Wotex.Lab.Documentation"
    end
  end
end
