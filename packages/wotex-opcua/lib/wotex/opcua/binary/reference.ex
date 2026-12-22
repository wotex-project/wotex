defmodule Wotex.OPCUA.Binary.Reference do
  @moduledoc """
  Converts one reference to another node, as you get it from Browse.

  It has the kind of reference, its direction, the other node, its names, class and type. The other node can be on another
  server; no connection is made to it.
  """

  alias Wotex.OPCUA.{Address, Binary, Error}
  alias Wotex.OPCUA.Binary.Names

  @classes [0, 1, 2, 4, 8, 16, 32, 64, 128]
  @type t :: %{
          reference_type_id: Address.t(),
          is_forward: boolean(),
          node_id: Names.expanded_node_id(),
          browse_name: Names.qualified_name(),
          display_name: Names.localized_text(),
          node_class: 0 | 1 | 2 | 4 | 8 | 16 | 32 | 64 | 128,
          type_definition: Names.expanded_node_id()
        }

  @doc "Encodes a validated, full reference in the standard field order."
  @spec encode(term()) :: {:ok, binary()} | {:error, Error.t()}
  def encode(
        %{
          reference_type_id: type,
          is_forward: direction,
          node_id: target,
          browse_name: browse,
          display_name: display,
          node_class: class,
          type_definition: definition
        } = value
      )
      when map_size(value) == 7 and class in @classes do
    with {:ok, type} <- Binary.encode_node_id(type),
         {:ok, direction} <- Binary.encode(:boolean, direction),
         {:ok, target} <- Names.encode(:expanded_node_id, target),
         {:ok, browse} <- Names.encode(:qualified_name, browse),
         {:ok, display} <- Names.encode(:localized_text, display),
         {:ok, class} <- Binary.encode(:uint32, class),
         {:ok, definition} <- Names.encode(:expanded_node_id, definition) do
      {:ok, type <> direction <> target <> browse <> display <> class <> definition}
    end
  end

  def encode(_), do: {:error, Error.new(:invalid_value)}

  @doc "Reads a reference. An unknown NodeClass is an error."
  @spec decode(term()) :: {:ok, t(), binary()} | {:error, Error.t()}
  def decode(bytes) do
    with {:ok, type, rest} <- Binary.decode_node_id(bytes),
         {:ok, direction, rest} <- Binary.decode(:boolean, rest),
         {:ok, target, rest} <- Names.decode(:expanded_node_id, rest),
         {:ok, browse, rest} <- Names.decode(:qualified_name, rest),
         {:ok, display, rest} <- Names.decode(:localized_text, rest),
         {:ok, class, rest} <- Binary.decode(:uint32, rest),
         true <- class in @classes,
         {:ok, definition, rest} <- Names.decode(:expanded_node_id, rest) do
      {:ok,
       %{
         reference_type_id: type,
         is_forward: direction,
         node_id: target,
         browse_name: browse,
         display_name: display,
         node_class: class,
         type_definition: definition
       }, rest}
    else
      {:error, _} = error -> error
      _ -> {:error, Error.new(:invalid_binary)}
    end
  end
end
