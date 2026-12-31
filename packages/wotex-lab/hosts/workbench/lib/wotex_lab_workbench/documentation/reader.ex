defmodule WotexLabWorkbench.Documentation.Reader do
  @moduledoc """
  Navigation, catalogue and search data shared by the two documentation renderers.

  The selected page travels separately. The hosted reader can keep this
  value across LiveView updates without retaining every page in the site.
  """

  @facets [
    {"collection", :collection},
    {"kind", :kind},
    {"locale", :locale},
    {"audience", :audience},
    {"version", :version},
    {"tag", :tags},
    {"status", :status}
  ]

  defstruct title: nil,
            cohort_digest: nil,
            home: "/docs/start/",
            navigation: [],
            api: [],
            packages: [],
            filters: %{},
            search: %{"records" => []}

  @type t :: %__MODULE__{
          title: String.t() | nil,
          cohort_digest: String.t() | nil,
          home: String.t(),
          navigation: list(),
          api: [{String.t(), [map()]}],
          packages: [map()],
          filters: %{String.t() => [String.t()]},
          search: map()
        }

  @doc "Keeps only the data the hosted or static reader needs alongside its selected page."
  @spec new(map() | nil, map()) :: t()
  def new(site, context \\ %{})
  def new(nil, _), do: %__MODULE__{}
  def new(%__MODULE__{} = reader, _), do: reader

  def new(site, context) do
    %__MODULE__{
      title: site.title,
      cohort_digest: site.cohort_digest,
      home: home(site),
      navigation: site.navigation,
      api: api(site.search),
      packages: packages(site.search),
      filters: filters(site.search),
      search: search(site, context)
    }
  end

  defp search(site, context) do
    search =
      Map.get(context, :search, %{
        "records" => site.search,
        "contract" => Map.get(site.metadata, "search_contract", %{"algorithm" => "embedded/v1"})
      })

    case search do
      %{"contract" => %{"algorithm" => "pagefind/v1"} = contract} ->
        # Mirror the shared renderer's browser fields. Build digests stay in the artifact.
        %{
          "records" => [],
          "contract" => Map.take(contract, ~w(schema_version algorithm path filters version))
        }

      embedded ->
        embedded
    end
  end

  defp home(site) do
    paths = navigation_paths(site.navigation)
    Enum.find(paths, &String.ends_with?(&1, "/start/")) || List.first(paths) || site.base_path
  end

  defp navigation_paths(items),
    do:
      Enum.flat_map(items, fn item ->
        if(item.path == "", do: [], else: [item.path]) ++ navigation_paths(item.children)
      end)

  defp api(records) do
    records
    |> Enum.filter(&(&1.kind in ["module", "openapi"]))
    |> Enum.map(
      &%{route: path(&1.route), title: &1.title, collection: &1.collection, version: &1.version}
    )
    |> Enum.uniq_by(& &1.route)
    |> Enum.sort_by(&{&1.collection, &1.title})
    |> Enum.group_by(& &1.collection)
    |> Enum.sort_by(fn {collection, _} -> collection end)
  end

  defp packages(records) do
    records
    |> Enum.filter(&("scope:package" in &1.tags))
    |> Enum.uniq_by(& &1.collection)
    |> Enum.map(
      &%{route: path(&1.route), collection_id: &1.collection, package_version: &1.version}
    )
    |> Enum.sort_by(& &1.collection_id)
  end

  # Local routes need only the path, including any percent-encoded characters.
  defp path(<<"/", next, _::binary>> = route) when next != ?/ do
    case :binary.match(route, ["?", "#"]) do
      :nomatch -> route
      {size, _} -> binary_part(route, 0, size)
    end
  end

  defp path(route), do: URI.parse(route).path

  defp filters(records) do
    Map.new(@facets, fn {field, key} ->
      values = Enum.reduce(records, %{}, fn record, set -> put_value(Map.get(record, key), set) end)
      {field, Enum.sort(Map.keys(values))}
    end)
  end

  defp put_value(values, set) when is_list(values), do: Enum.reduce(values, set, &put_text/2)
  defp put_value(value, set), do: put_text(value, set)

  defp put_text(value, set) when is_binary(value), do: Map.put(set, value, true)
  defp put_text(_, set), do: set
end
