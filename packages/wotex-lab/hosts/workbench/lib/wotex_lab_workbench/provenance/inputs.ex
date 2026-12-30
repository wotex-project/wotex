defmodule WotexLabWorkbench.Provenance.Inputs do
  @moduledoc false

  alias Wotex.Lab.Documentation
  alias Wotex.Lab.Evidence.Digest

  @patterns ["lib/**/*.ex", "mix.exs", "priv/**/*"]

  @doc "Source paths shared by the tree digest and its compiler dependencies."
  @spec patterns() :: [String.t()]
  def patterns, do: @patterns

  @doc "List watched files and identify changes in wildcard membership."
  @spec scan(Path.t()) :: %{files: [Path.t()], specs: [Path.t()], membership: String.t()}
  def scan(root) do
    specs =
      case Documentation.directory(root) do
        {:ok, dir} -> Path.wildcard(Path.join(dir, "specs/WLB.*.md"))
        :error -> []
      end

    sources =
      @patterns
      |> Enum.flat_map(&Path.wildcard(Path.join(root, &1), match_dot: true))
      |> Enum.filter(&File.regular?/1)

    files = Enum.sort(specs ++ sources)
    membership = Digest.bytes(:erlang.term_to_binary(files))
    %{files: files, specs: specs, membership: membership}
  end
end
