defmodule Wotex.Lab.Graph.Render do
  @moduledoc """
  Writes the graph in different formats.

  These are JSON, JSON-LD 1.1, Turtle, an index with one JSON object on each line, `llms.txt` and simple YAML. The same graph
  always gives the same text. `check_turtle/1` finds simple mistakes in Turtle, but is not a complete parser.
  """

  @lab_iri "urn:wotex:lab:graph:"
  @wl "https://wotex.io/lab/graph#"
  @rdfs "http://www.w3.org/2000/01/rdf-schema#"
  @xsd "http://www.w3.org/2001/XMLSchema#"

  @type check_error :: {:undeclared_prefix | :unparsed | :unterminated, String.t()}

  @doc "The `/.well-known/wotex` document."
  @spec well_known(map()) :: map()
  def well_known(graph) do
    package = graph["package"]

    %{
      "schema_version" => graph["schema_version"],
      "kind" => "wotex_lab_well_known",
      "package" =>
        Map.take(package, ["name", "version", "revision", "source_digest", "repository"]),
      "generated_at" => graph["generated_at"],
      "generator" => graph["generator"],
      "representations" => graph["representations"],
      "deployment" => "none",
      "note" =>
        "Accepted endpoint paths of the WLB.07 machine interface; not a running deployment.",
      "status" => Map.get(graph, "lab_status", %{})
    }
  end

  @doc "Returns the graph as JSON-LD 1.1. The context is included."
  @spec jsonld(map()) :: map()
  def jsonld(graph) do
    outgoing = Enum.group_by(graph["edges"], & &1["from"])

    nodes =
      Enum.map(graph["nodes"], fn node ->
        node
        |> Map.delete("id")
        |> Map.delete("type")
        |> Map.new(fn {key, value} -> {"wl:" <> camel(key), literal_ld(value)} end)
        |> Map.put("@id", @lab_iri <> node["id"])
        |> Map.put("@type", "wl:" <> type_name(node["type"]))
        |> Map.merge(edges_ld(Map.get(outgoing, node["id"], [])))
      end)

    %{
      "@context" => %{
        "@version" => 1.1,
        "wl" => @wl,
        "rdfs" => @rdfs,
        "xsd" => @xsd,
        "label" => "rdfs:label"
      },
      "@id" => @lab_iri <> "manifest",
      "@type" => "wl:Graph",
      "wl:schemaVersion" => graph["schema_version"],
      "wl:generatedAt" => graph["generated_at"],
      "@graph" => nodes
    }
  end

  @doc "The RDF 1.1 Turtle form of the graph."
  @spec turtle(map()) :: binary()
  def turtle(graph) do
    IO.iodata_to_binary([
      "@prefix wl: <#{@wl}> .\n",
      "@prefix rdfs: <#{@rdfs}> .\n",
      "@prefix xsd: <#{@xsd}> .\n\n",
      Enum.map(graph["nodes"], &turtle_node/1),
      Enum.map(graph["edges"], &turtle_edge/1)
    ])
  end

  @doc "The fixture index."
  @spec fixtures_index(map()) :: map()
  def fixtures_index(graph) do
    %{
      "schema_version" => graph["schema_version"],
      "kind" => "wotex_lab_fixture_index",
      "generated_at" => graph["generated_at"],
      "note" => "Expected outputs are separate files that the conformance target never receives.",
      "fixtures" => graph["fixtures"]
    }
  end

  @doc "The documentation index as JSON Lines (one object per line)."
  @spec docs_index(map()) :: binary()
  def docs_index(graph) do
    Enum.map_join(graph["documents"], "\n", fn document ->
      {:ok, line} = Wotex.JSON.encode(document)
      line
    end) <> "\n"
  end

  @doc "The `llms.txt` document."
  @spec llms(map()) :: binary()
  def llms(graph) do
    package = graph["package"]
    status = graph["lab_status"]

    specs =
      graph["specifications"]
      |> Enum.filter(&(&1["package"] == "wotex_lab"))
      |> Enum.map(fn spec ->
        "- [#{spec["id"]}](#{spec["source_url"]}): implementation #{spec["implementation_status"]}, " <>
          "evidence #{spec["evidence_status"]}, adoption #{spec["adoption_status"]}"
      end)

    cookbooks =
      Enum.map(graph["cookbooks"], fn cookbook ->
        "- [#{cookbook["id"]}](#{cookbook["source_url"]}): #{cookbook["title"]} " <>
          "(lane #{cookbook["lane"]}, notebook evidence #{cookbook["evidence"]})"
      end)

    upstream =
      graph["packages"]
      |> Enum.reject(&(&1["name"] == "wotex_lab"))
      |> Enum.map(fn upstream ->
        "- [#{upstream["name"]}](#{upstream["source_url"]}): " <>
          "source snapshot #{upstream["observed_on"]}; Hex #{upstream["artifact"]["hex_observation"]}"
      end)

    questions =
      Enum.map(graph["questions"], fn question ->
        "- #{question["question"]} #{question["statement"]} " <>
          "(package #{question["package"]}, spec #{question["spec"]}, seam #{question["seam"]})"
      end)

    """
    # Wotex Lab

    > An independent WoT consumer laboratory for Elixir, OTP and Nx. Version #{package["version"]} at revision #{package["revision"]}; WLB.07 implementation #{status["implementation_status"]}, evidence #{status["evidence_status"]}, adoption #{status["adoption_status"]}. No wotex package is published on Hex at this revision; the graph is a source snapshot with content digests, not a deployment.

    Statuses in this file are copied verbatim from the catalogues. Upstream evidence and adoption axes absent in source are `not_reported`, never inferred.

    ## Specifications

    #{Enum.join(specs, "\n")}

    ## Cookbooks

    #{Enum.join(cookbooks, "\n")}

    ## Ownership

    #{Enum.join(questions, "\n")}

    ## Upstream source snapshots

    #{Enum.join(upstream, "\n")}

    ## Optional

    - [Completion contract](#{document_url(graph, package["completion_plan"])}): accepted work packages, not an execution tracker
    - [Historical source baseline](#{package["source_url"]}/priv/provenance/source-index.json): immutable inspected revisions and their then-observed catalogue statuses
    """
  end

  defp document_url(graph, path) do
    case Enum.find(graph["documents"] || [], &(&1["path"] == path)) do
      %{"source_url" => url} -> url
      nil -> graph["package"]["source_url"]
    end
  end

  @doc "Writes data as YAML. The same data always gives the same text."
  @spec yaml(term()) :: binary()
  def yaml(value), do: yaml(value, 0) <> "\n"

  @doc "Checks a Turtle document at the token level: prefixes, IRIs, literals and terminators."
  @spec check_turtle(binary()) :: :ok | {:error, check_error()}
  def check_turtle(document) when is_binary(document) do
    prefixes =
      ~r/^@prefix ([A-Za-z][\w-]*): <[^\s<>"{}|^`\\]*> \.$/m
      |> Regex.scan(document)
      |> Enum.map(&Enum.at(&1, 1))

    body = Regex.replace(~r/^@prefix .*$/m, document, "")

    tokens =
      Regex.scan(
        ~r/<[^\s<>"{}|^`\\]*>|"(?:[^"\\]|\\.)*"|[A-Za-z][\w-]*:[\w.-]*|\btrue\b|\bfalse\b|\ba\b|-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?|[;,.]|\S+/,
        body
      )
      |> List.flatten()

    case check_tokens(tokens, prefixes) do
      :ok -> check_terminators(body)
      {:error, reason} -> {:error, reason}
    end
  end

  defp check_tokens(tokens, prefixes) do
    Enum.reduce_while(tokens, :ok, fn token, :ok ->
      cond do
        String.starts_with?(token, "<") or String.starts_with?(token, "\"") -> {:cont, :ok}
        token in ["a", "true", "false", ";", ",", "."] -> {:cont, :ok}
        Regex.match?(~r/\A-?\d+(?:\.\d+)?(?:[eE][+-]?\d+)?\z/, token) -> {:cont, :ok}
        prefixed?(token, prefixes) -> {:cont, :ok}
        Regex.match?(~r/\A[A-Za-z][\w-]*:/, token) -> {:halt, {:error, {:undeclared_prefix, token}}}
        true -> {:halt, {:error, {:unparsed, token}}}
      end
    end)
  end

  defp prefixed?(token, prefixes) do
    case String.split(token, ":", parts: 2) do
      [prefix, _] -> prefix in prefixes
      _ -> false
    end
  end

  # Every non-blank line closes a statement (` .`) or continues one (` ;`, ` ,`),
  # and the document ends with a closed statement.
  defp check_terminators(body) do
    lines =
      body
      |> String.split("\n")
      |> Enum.map(&String.trim_trailing/1)
      |> Enum.reject(&(String.trim(&1) == ""))

    open = Enum.find(lines, fn line -> not String.ends_with?(line, [" .", " ;", " ,"]) end)
    last = List.last(lines)

    cond do
      open != nil -> {:error, {:unterminated, String.slice(open, 0, 80)}}
      last != nil and not String.ends_with?(last, " .") -> {:error, {:unterminated, last}}
      true -> :ok
    end
  end

  defp turtle_edge(edge) do
    [
      "<",
      @lab_iri,
      edge["from"],
      "> wl:",
      camel(edge["relation"]),
      " <",
      @lab_iri,
      edge["to"],
      "> .\n"
    ]
  end

  defp turtle_node(node) do
    properties =
      node
      |> Map.drop(["id", "type"])
      |> Enum.sort()
      |> Enum.flat_map(fn {key, value} -> turtle_property(key, value) end)

    ["<", @lab_iri, node["id"], "> a wl:", type_name(node["type"]), properties, " .\n\n"]
  end

  defp turtle_property(key, values) when is_list(values) do
    name = camel(key)
    for value <- values, scalar?(value), do: predicate(name, value)
  end

  defp turtle_property(key, values) when is_map(values) do
    name = camel(key)

    for {nested, value} <- Enum.sort(values), scalar?(value) do
      predicate([name, "_", camel(nested)], value)
    end
  end

  defp turtle_property(_, nil), do: []
  defp turtle_property(key, value), do: [predicate(camel(key), value)]

  defp predicate(name, value), do: [" ;\n    wl:", name, " ", turtle_literal(value)]

  defp turtle_literal(value) when is_boolean(value), do: to_string(value)
  defp turtle_literal(value) when is_number(value), do: to_string(value)

  defp turtle_literal(value) when is_binary(value) do
    {:ok, encoded} = Wotex.JSON.encode(value)
    encoded
  end

  defp scalar?(value), do: is_binary(value) or is_number(value) or is_boolean(value)

  defp edges_ld([]), do: %{}

  defp edges_ld(edges) do
    edges
    |> Enum.group_by(& &1["relation"], &%{"@id" => @lab_iri <> &1["to"]})
    |> Map.new(fn {relation, targets} -> {"wl:" <> camel(relation), targets} end)
  end

  defp literal_ld(value) when is_map(value),
    do: Map.new(value, fn {key, nested} -> {"wl:" <> camel(key), literal_ld(nested)} end)

  defp literal_ld(value) when is_list(value), do: Enum.map(value, &literal_ld/1)
  defp literal_ld(value), do: value

  defp type_name(type) do
    type
    |> :binary.split(["_", "-"], [:global])
    |> Enum.map_join(&String.capitalize/1)
  end

  defp camel(key) do
    key = to_string(key)

    case :binary.split(key, ["_", "-"], [:global]) do
      [single] -> single
      [head | tail] -> head <> Enum.map_join(tail, &String.capitalize/1)
    end
  end

  defp yaml(value, indent) when is_map(value) and map_size(value) == 0 and indent >= 0, do: "{}"
  defp yaml([], _), do: "[]"

  defp yaml(value, indent) when is_map(value) do
    value
    |> Enum.sort()
    |> Enum.map_join("\n", fn {key, nested} ->
      pad(indent) <> yaml_scalar(to_string(key)) <> ":" <> yaml_nested(nested, indent)
    end)
  end

  defp yaml(value, indent) when is_list(value) do
    Enum.map_join(value, "\n", fn item -> pad(indent) <> "-" <> yaml_nested(item, indent) end)
  end

  defp yaml(value, _), do: yaml_scalar(value)

  defp yaml_nested(value, indent)
       when (is_map(value) and map_size(value) > 0) or (is_list(value) and value != []),
       do: "\n" <> yaml(value, indent + 2)

  defp yaml_nested(value, indent), do: " " <> yaml(value, indent)

  defp yaml_scalar(nil), do: "null"
  defp yaml_scalar(value) when is_boolean(value) or is_number(value), do: to_string(value)

  defp yaml_scalar(value) when is_binary(value) do
    {:ok, encoded} = Wotex.JSON.encode(value)
    encoded
  end

  defp pad(indent), do: String.duplicate(" ", indent)
end
