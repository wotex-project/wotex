defmodule Wotex.Workspace.DocModules do
  @moduledoc """
  Finds documentation that names a module which does not exist.

  ExDoc warns about an unknown function of a known module, but it silently shows an
  unknown module as plain text. A renamed module can therefore stay in the documentation
  for a long time. This check reads the Elixir sources, README files and usage rules of
  the packages, and reports names such as `` `Wotex.Form` `` that no source defines.

  Only names in backticks that start with `Wotex.` or `WotexContinuum` are checked. A
  prefix that is shared by other modules, such as `Wotex.Lab.Metrics`, is allowed.
  Specifications are not checked, because they may name modules that are still planned.
  """

  alias Wotex.Workspace

  @typedoc "A name without a module, and where it is."
  @type unknown :: %{file: Path.t(), line: pos_integer(), module: String.t()}

  @patterns [
    "packages/*/lib/**/*.ex",
    "packages/*/README.md",
    "packages/*/usage-rules.md",
    "README.md"
  ]
  @definition ~r/^\s*(?:defmodule|defprotocol)\s+([A-Z][\w.]*)/m
  @reference ~r/`(?:[mct]:)?((?:Wotex\.|WotexContinuum\b)[\w.]*)[^`\n]*`/

  @doc "Reports every unknown module that the documentation below `root` names."
  @spec check(Path.t()) :: [unknown()]
  def check(root \\ Workspace.root()) do
    files = Enum.flat_map(@patterns, &Path.wildcard(Path.join(root, &1)))
    texts = Map.new(files, &{Path.relative_to(&1, root), File.read!(&1)})
    known = known(texts)

    for {file, text} <- Enum.sort(texts),
        {line, number} <- Enum.with_index(String.split(text, "\n"), 1),
        module <- references(line),
        not MapSet.member?(known, module),
        do: %{file: file, line: number, module: module}
  end

  @doc "Formats a result as `file:line: unknown module NAME`."
  @spec format(unknown()) :: String.t()
  def format(%{file: file, line: line, module: module}),
    do: "#{file}:#{line}: unknown module #{module}"

  # Every defined module, and every prefix of one.
  defp known(texts) do
    for {file, text} <- texts,
        String.ends_with?(file, ".ex"),
        [_, module] <- Regex.scan(@definition, text),
        prefix <- prefixes(module),
        into: MapSet.new(),
        do: prefix
  end

  defp prefixes(module) do
    module
    |> String.split(".")
    |> Enum.scan(&(&2 <> "." <> &1))
  end

  defp references(line) do
    for [_, name] <- Regex.scan(@reference, line), do: module(name)
  end

  # `Wotex.Form.new` names a function; the module is the part with capitals.
  defp module(name) do
    name
    |> String.split(".")
    |> Enum.take_while(&(&1 =~ ~r/^[A-Z]/))
    |> Enum.join(".")
  end
end
