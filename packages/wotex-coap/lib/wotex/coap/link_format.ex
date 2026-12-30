defmodule Wotex.CoAP.LinkFormat do
  @moduledoc """
  Reads the list of resources of a CoAP device (RFC 6690).

  A device gives it at `/.well-known/core`. Each link has an address and attributes, in their original order. If an attribute that
  may occur once is there twice, that is an error, or the first is used where the RFC says so. Links are not opened.
  """

  alias Wotex.CoAP.Error
  alias Wotex.CoAP.LinkFormat.Attribute

  @limits %{max_body_bytes: 65_536, max_links: 256, max_attributes: 32, max_token_bytes: 1024}
  @type link :: %{href: binary(), attributes: [{binary(), binary() | true}]}

  @doc "Decodes a complete UTF-8 body under optionally lowered, unique D03 scanning limits."
  @spec decode(term(), term()) :: {:ok, [link()]} | {:error, Error.t()}
  def decode(body, options \\ []) do
    with {:ok, limits} <- options(options, %{}),
         :ok <- body(body, limits.max_body_bytes) do
      if body == "", do: {:ok, []}, else: links(body, limits, [], 0)
    end
  end

  defp options([], values), do: {:ok, Map.merge(@limits, values)}

  defp options([{key, value} | rest], values)
       when is_map_key(@limits, key) and not is_map_key(values, key) and is_integer(value) and
              value >= 1 do
    if value <= Map.fetch!(@limits, key),
      do: options(rest, Map.put(values, key, value)),
      else: failure(:invalid_link_options)
  end

  defp options(_, _), do: failure(:invalid_link_options)

  defp body(value, limit) when is_binary(value) and byte_size(value) > limit,
    do: limit(:body, limit)

  defp body(value, _) when is_binary(value), do: text(value)
  defp body(_, _), do: failure(:invalid_link_format)

  defp text(<<>>), do: :ok
  defp text(<<point::utf8, rest::binary>>) when point >= 32 and point != 127, do: text(rest)
  defp text(_), do: failure(:invalid_link_format)

  defp links(_, limits, _, count) when count >= limits.max_links,
    do: limit(:links, limits.max_links)

  defp links(<<"<", rest::binary>>, limits, links, count) do
    with {:ok, href, rest} <- scan(rest, :uri, limits.max_token_bytes),
         true <- Attribute.uri?(href),
         {:ok, attributes, rest} <- attributes(rest, limits, [], %{}, 0) do
      link = %{href: href, attributes: attributes}

      case rest do
        <<>> -> {:ok, Enum.reverse([link | links])}
        <<",", more::binary>> when more != "" -> links(more, limits, [link | links], count + 1)
        _ -> failure(:invalid_link_format)
      end
    else
      false -> failure(:invalid_link_format)
      error -> error
    end
  end

  defp links(_, _, _, _), do: failure(:invalid_link_format)

  defp attributes(<<";", _::binary>>, limits, _, _, count)
       when count >= limits.max_attributes,
       do: limit(:attributes, limits.max_attributes)

  defp attributes(<<";", rest::binary>>, limits, attributes, seen, count) do
    with {:ok, name, rest} <- scan(rest, :name, limits.max_token_bytes),
         {:ok, value, quoted, rest} <- value(rest, limits.max_token_bytes),
         true <- Attribute.valid?(name, value, quoted),
         {:ok, attributes, seen} <- retain(name, value, attributes, seen) do
      attributes(rest, limits, attributes, seen, count + 1)
    else
      false -> failure(:invalid_link_format)
      error -> error
    end
  end

  defp attributes(rest, _, attributes, _, _), do: {:ok, Enum.reverse(attributes), rest}

  defp retain(name, value, attributes, seen) do
    key = String.downcase(name, :ascii)
    repeated = Map.has_key?(seen, key)

    cond do
      key == "href" or (repeated and key in ~w(rt if sz anchor media type)) ->
        failure(:invalid_link_format)

      repeated and key in ~w(rel title title* obs) ->
        {:ok, attributes, seen}

      true ->
        value = if key == "obs", do: true, else: value
        {:ok, [{name, value} | attributes], Map.put(seen, key, true)}
    end
  end

  defp value(<<"=\"", rest::binary>>, limit) do
    with {:ok, value, rest} <- scan(rest, :quoted, limit),
         do: {:ok, value, true, rest}
  end

  defp value(<<"=", rest::binary>>, limit) do
    with {:ok, value, rest} <- scan(rest, :token, limit),
         do: {:ok, value, false, rest}
  end

  defp value(rest, _), do: {:ok, true, false, rest}

  # Count bytes on the wire, including both bytes of a quoted pair. Keep
  # only the final token so one link never retains the whole discovery body.
  defp scan(input, mode, limit) do
    case span(input, mode, limit) do
      {:ok, left, rest} ->
        part = binary_part(input, 0, limit - left)
        {:ok, token(part, mode), rest}

      :limit ->
        limit(:token, limit)

      :invalid ->
        failure(:invalid_link_format)
    end
  end

  defp span(<<">", rest::binary>>, :uri, left), do: {:ok, left, rest}
  defp span(<<"\"", rest::binary>>, :quoted, left), do: {:ok, left, rest}

  defp span(<<"\\", byte, rest::binary>>, :quoted, left) when byte in 32..126,
    do: if(left >= 2, do: span(rest, :quoted, left - 2), else: :limit)

  defp span(<<"\\", _::binary>>, :quoted, _), do: :invalid
  defp span(<<>>, mode, left) when mode in [:token, :name], do: {:ok, left, ""}
  defp span(<<>>, _, _), do: :invalid
  defp span(<<"=", _::binary>> = rest, :name, left), do: {:ok, left, rest}

  defp span(<<byte, _::binary>> = rest, mode, left)
       when byte in [?;, ?,] and mode in [:name, :token],
       do: {:ok, left, rest}

  defp span(_, _, 0), do: :limit
  defp span(<<_, rest::binary>>, mode, left), do: span(rest, mode, left - 1)

  defp token(bytes, :quoted) do
    case :binary.match(bytes, "\\") do
      :nomatch -> :binary.copy(bytes)
      _ -> unescape(bytes, <<>>)
    end
  end

  defp token(bytes, _), do: :binary.copy(bytes)

  defp unescape(<<>>, value), do: value

  defp unescape(<<"\\", byte, rest::binary>>, value),
    do: unescape(rest, <<value::binary, byte>>)

  defp unescape(<<byte, rest::binary>>, value), do: unescape(rest, <<value::binary, byte>>)

  defp limit(field, value), do: {:error, Error.new(:link_limit, field, %{limit: value})}
  defp failure(code), do: {:error, Error.new(code)}
end
