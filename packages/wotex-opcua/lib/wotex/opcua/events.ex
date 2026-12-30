defmodule Wotex.OPCUA.Events do
  @moduledoc false

  alias Wotex.OPCUA.{Address, Error}

  defguardp identifier(value) when value in 1..4_294_967_295

  @doc false
  @spec project(term(), term(), map()) :: {:ok, map(), map()} | {:error, Error.t()}
  def project(
        %{
          "EventId" => %{"base64" => id, "type" => "bytes"} = encoded,
          "EventType" => type,
          "SourceNode" => source,
          "Time" => time,
          "Message" => %{"locale" => locale, "text" => text} = message,
          "Severity" => severity
        } = event,
        %{
          "sequence" => sequence,
          "position" => position,
          "client_handle" => handle,
          "subscription" => sub,
          "publish_time" => published,
          "generation" => generation
        } = metadata,
        namespaces
      )
      when map_size(event) == 6 and map_size(message) == 2 and map_size(metadata) == 6 and
             byte_size(id) in 4..344 and severity in 1..1000 and position in 0..15 and
             time in -9_223_372_036_854_775_808..9_223_372_036_854_775_807 and
             published in -9_223_372_036_854_775_808..9_223_372_036_854_775_807 and
             identifier(sequence) and identifier(handle) and
             identifier(sub) and generation in 1..18_446_744_073_709_551_615 do
    with {:ok, bytes} when byte_size(bytes) in 1..256 <- Base.decode64(id),
         true <- valid_id?(encoded, bytes, id),
         true <- message?(locale, text),
         {:ok, kind} <- node_id(type, namespaces),
         {:ok, node} <- node_id(source, namespaces),
         true <- byte_size(Jason.encode!(event)) <= 4096 do
      payload = %{event | "EventId" => bytes, "EventType" => kind, "SourceNode" => node}

      {:ok, payload,
       %{
         sequence: sequence,
         position: position,
         client_handle: handle,
         subscription: sub,
         publish_time: published,
         generation: generation
       }}
    else
      _ -> invalid()
    end
  end

  def project(_, _, _), do: invalid()

  defp valid_id?(encoded, bytes, id), do: map_size(encoded) == 2 and Base.encode64(bytes) == id
  defp message?(locale, text), do: optional?(locale, 64) and optional?(text, 1024)
  defp optional?(nil, _), do: true
  defp optional?(v, max), do: is_binary(v) and byte_size(v) <= max and String.valid?(v)

  defp node_id(text, ns) when is_binary(text) and byte_size(text) <= 2048 do
    with {:ok, node} <- Address.new(text),
         true <- node.namespace == 0 or Map.has_key?(ns, node.namespace),
         false <- node.namespace == 0 and node.kind == :numeric and node.identifier in [0, 3035] do
      {:ok, node}
    else
      _ -> :error
    end
  end

  defp node_id(_, _), do: :error
  defp invalid, do: {:error, Error.new(:invalid_native_frame)}

  @doc false
  @spec next?(map() | nil, map()) :: boolean()
  def next?(nil, m), do: m.position == 0

  def next?(previous, m) do
    same =
      Map.take(previous, [:client_handle, :generation, :subscription]) ==
        Map.take(m, [:client_handle, :generation, :subscription])

    following = if previous.sequence == 4_294_967_295, do: 1, else: previous.sequence + 1

    same and
      ((m.sequence == previous.sequence and m.position == previous.position + 1) or
         (m.sequence == following and m.position == 0))
  end
end
