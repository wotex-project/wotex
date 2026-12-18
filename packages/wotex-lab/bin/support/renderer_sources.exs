Code.require_file("archive_repository.exs", __DIR__)

defmodule Wotex.Lab.Check.RendererSources do
  @moduledoc false

  alias Wotex.Lab.Check.ArchiveRepository

  @type t :: [{:doc_shell | :phoenix_assets, Path.t()}]

  @spec select(keyword()) :: {:ok, t()} | {:error, String.t()}
  def select(options) do
    case {Keyword.fetch(options, :doc_shell_source), Keyword.fetch(options, :phoenix_assets_source)} do
      {:error, :error} ->
        {:ok, []}

      {{:ok, doc_shell}, {:ok, assets}} ->
        with {:ok, doc_shell} <- project(doc_shell, "--doc-shell-source"),
             {:ok, assets} <- project(assets, "--phoenix-assets-source") do
          {:ok, [doc_shell: doc_shell, phoenix_assets: assets]}
        end

      _ ->
        {:error, "supply both --doc-shell-source and --phoenix-assets-source or neither"}
    end
  end

  defp project(path, option) do
    if is_binary(path) and path != "" and File.regular?(Path.join(path, "mix.exs")),
      do: {:ok, Path.expand(path)},
      else: {:error, "#{option} must name a Mix project"}
  end

  @spec arguments(t()) :: [String.t()]
  def arguments([]), do: []

  def arguments(sources),
    do: [
      "--doc-shell-source",
      sources[:doc_shell],
      "--phoenix-assets-source",
      sources[:phoenix_assets]
    ]

  @spec environment(t()) :: [{String.t(), Path.t() | nil}]
  def environment(sources) do
    [
      {"DOC_SHELL_CANDIDATE", sources[:doc_shell]},
      {"PHOENIX_ASSETS_CANDIDATE", sources[:phoenix_assets]}
    ]
  end

  # A published installation keeps the project and the complete lock byte for byte.
  # Only an explicit pair of locally built archives may replace their own pins.
  @spec stage!(Path.t(), [ArchiveRepository.archive()]) :: :ok
  def stage!(_, []), do: :ok

  def stage!(consumer, candidates) do
    versions =
      candidates
      |> Enum.filter(&(&1.name in ["doc_shell", "phoenix_assets"]))
      |> Map.new(&{&1.name, &1.version})

    project = Path.join(consumer, "mix.exs")
    quoted = Code.string_to_quoted!(File.read!(project))

    {quoted, changed} =
      Macro.prewalk(quoted, MapSet.new(), fn
        {name, requirement}, changed
        when name in [:doc_shell, :phoenix_assets] and is_binary(requirement) ->
          version = Map.fetch!(versions, Atom.to_string(name))
          {{name, "== " <> version}, MapSet.put(changed, name)}

        node, changed ->
          {node, changed}
      end)

    changed == MapSet.new([:doc_shell, :phoenix_assets]) ||
      raise(ArgumentError, "Workbench candidate source omitted its renderer requirements")

    source =
      quoted
      |> Macro.to_string()
      |> Code.format_string!()
      |> IO.iodata_to_binary()

    File.write!(project, source)

    path = Path.join(consumer, "mix.lock")

    lock =
      path
      |> ArchiveRepository.read_lock!()
      |> Map.drop([:doc_shell, :phoenix_assets])

    File.write!(
      path,
      inspect(lock,
        pretty: true,
        limit: :infinity,
        printable_limit: :infinity,
        width: 120
      ) <> "\n"
    )
  end
end
