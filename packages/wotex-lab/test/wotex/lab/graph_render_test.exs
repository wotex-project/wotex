defmodule Wotex.Lab.GraphRenderTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Lab.Graph.Render

  @first %{"@id" => "urn:wotex:lab:graph:first"}
  @second %{"@id" => "urn:wotex:lab:graph:second"}
  @third %{"@id" => "urn:wotex:lab:graph:third"}

  test "JSON-LD keeps each node's outgoing relations in input order, including repeated targets" do
    graph = %{
      "nodes" => [
        %{"id" => "first", "type" => "test-node", "from_source" => [%{"is-live" => false}]},
        %{"id" => "second", "type" => "test_node"},
        %{"id" => "third", "type" => "item"}
      ],
      "edges" => [
        edge("first", "input_from", "third"),
        edge("second", "input_from", "first"),
        edge("first", "points-to", "second"),
        edge("first", "input_from", "second"),
        edge("first", "input_from", "third")
      ]
    }

    assert Render.jsonld(graph)["@graph"] == [
             Map.merge(@first, %{
               "@type" => "wl:TestNode",
               "wl:fromSource" => [%{"wl:isLive" => false}],
               "wl:inputFrom" => [@third, @second, @third],
               "wl:pointsTo" => [@second]
             }),
             Map.merge(@second, %{"@type" => "wl:TestNode", "wl:inputFrom" => [@first]}),
             Map.put(@third, "@type", "wl:Item")
           ]
  end

  test "Turtle orders scalar properties, quotes strings and closes nodes with and without properties" do
    graph = %{
      "nodes" => [
        %{
          "id" => "first",
          "type" => "test-node",
          "values" => [false, nil, %{}, 3.5, "a\n\"b\""],
          "source_info" => %{"two-words" => "Måne", "absent" => nil, "active" => true},
          "name" => "local"
        },
        %{"id" => "second", "type" => "item", "empty" => [], "absent" => nil}
      ],
      "edges" => [edge("first", "points-to", "second"), edge("second", "input_from", "first")]
    }

    assert Render.turtle(graph) ==
             ~S"""
             @prefix wl: <https://wotex.io/lab/graph#> .
             @prefix rdfs: <http://www.w3.org/2000/01/rdf-schema#> .
             @prefix xsd: <http://www.w3.org/2001/XMLSchema#> .

             <urn:wotex:lab:graph:first> a wl:TestNode ;
                 wl:name "local" ;
                 wl:sourceInfo_active true ;
                 wl:sourceInfo_twoWords "Måne" ;
                 wl:values false ;
                 wl:values 3.5 ;
                 wl:values "a\n\"b\"" .

             <urn:wotex:lab:graph:second> a wl:Item .

             <urn:wotex:lab:graph:first> wl:pointsTo <urn:wotex:lab:graph:second> .
             <urn:wotex:lab:graph:second> wl:inputFrom <urn:wotex:lab:graph:first> .
             """
  end

  defp edge(from, relation, to), do: %{"from" => from, "relation" => relation, "to" => to}
end
