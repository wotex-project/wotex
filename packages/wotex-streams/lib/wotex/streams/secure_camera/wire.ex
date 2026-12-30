defmodule Wotex.Streams.SecureCamera.Wire do
  @moduledoc false

  alias Wotex.Streams.LiveCamera.Wire, as: Framing
  alias Wotex.Streams.Schema
  alias Wotex.Streams.SecureCamera.{Presentation, Route}

  @transport "RTP/AVP/TCP;unicast;interleaved=0-1"

  @doc "Builds one request for the already verified socket."
  @spec request(1..4, Route.t(), binary() | nil, binary()) :: nonempty_list()
  def request(seq, route, session, credential) do
    uri = route.input["uri"]

    {method, target, header} =
      case seq do
        1 -> {"DESCRIBE", uri, "Accept: application/sdp"}
        2 -> {"SETUP", track(route), "Transport: " <> @transport}
        3 -> {"PLAY", uri <> "/", "Session: " <> session}
        4 -> {"TEARDOWN", uri <> "/", "Session: " <> session}
      end

    [
      method,
      " ",
      target,
      " RTSP/1.0\r\nCSeq: ",
      to_string(seq),
      "\r\nAuthorization: Basic ",
      credential,
      "\r\n",
      header,
      "\r\n\r\n"
    ]
  end

  @doc "Retires complete media before TEARDOWN. A reply received before its request is invalid."
  @spec quiesce(binary(), non_neg_integer()) :: {:ok, binary(), non_neg_integer()} | {:error, map()}
  def quiesce(bytes, _) when byte_size(bytes) > 32_768, do: error()
  def quiesce("", count), do: {:ok, "", count}
  def quiesce(_, count) when count >= 512, do: Schema.error("capacity")

  def quiesce(bytes, count) do
    case Framing.packet(bytes, 1500) do
      {:ok, _, _, rest} -> quiesce(rest, count + 1)
      :more -> {:ok, bytes, count}
      error -> error
    end
  end

  @doc "Consumes only the expected reply, retaining any media coalesced with PLAY."
  @spec response(binary(), 1..4, Route.t(), term()) ::
          :more | {:ok, term(), binary()} | {:error, map()}
  def response(bytes, seq, route, session) when byte_size(bytes) <= 32_768 do
    case :binary.match(bytes, "\r\n\r\n") do
      :nomatch when byte_size(bytes) < 2048 ->
        :more

      {size, 4} when size <= 2044 ->
        <<head::binary-size(^size), "\r\n\r\n", body::binary>> = bytes
        parse(:binary.split(head, "\r\n", [:global]), body, seq, route, session)

      _ ->
        error()
    end
  end

  def response(_, _, _, _), do: error()

  defp parse(["RTSP/1.0 200 OK" | lines], body, seq, route, session) do
    with {:ok, fields} <- headers(lines, %{}),
         {text, fields} <- Map.pop(fields, "cseq"),
         true <- text == Integer.to_string(seq),
         {server, fields} <- Map.pop(fields, "server"),
         true <- is_nil(server) or Regex.match?(~r/\A[ -~]{1,96}\z/, server) do
      result(seq, fields, body, route, session)
    else
      _ -> error()
    end
  end

  defp parse(["RTSP/1.0 401 " <> _ | _], _, _, _, _), do: Schema.error("unauthorized")
  defp parse(_, _, _, _, _), do: error()

  defp headers([], fields), do: {:ok, fields}

  defp headers([line | lines], fields) do
    with [key, value] <- :binary.split(line, ": "),
         true <- Regex.match?(~r/\A[A-Za-z-]{1,32}\z/, key),
         name <- String.downcase(key, :ascii),
         false <- Map.has_key?(fields, name) do
      headers(lines, Map.put(fields, name, value))
    else
      _ -> :error
    end
  end

  defp result(
         1,
         %{"content-type" => "application/sdp", "content-base" => base, "content-length" => length} =
           h,
         body,
         route,
         nil
       )
       when map_size(h) == 3 do
    with true <- base == route.input["uri"] <> "/",
         {:ok, n} when n > 0 <- number(length, 4096) do
      cond do
        byte_size(body) < n -> :more
        byte_size(body) != n -> error()
        Presentation.valid?(body, route) -> {:ok, nil, ""}
        true -> error()
      end
    else
      _ -> error()
    end
  end

  defp result(
         2,
         %{"transport" => @transport <> ";ssrc=" <> hex, "session" => field} = h,
         "",
         _,
         nil
       )
       when map_size(h) == 2 and byte_size(hex) == 8 do
    with {:ok, <<ssrc::32>>} when ssrc != 0 <- Base.decode16(hex, case: :mixed),
         {:ok, id, timeout} <- session(field) do
      {:ok, {id, timeout, ssrc}, ""}
    else
      _ -> error()
    end
  end

  defp result(3, %{"session" => field, "rtp-info" => info} = h, body, route, session)
       when map_size(h) == 2 do
    with true <- matches?(field, session),
         ["url=" <> target | fields] <- :binary.split(info, ";", [:global]),
         true <- target == track(route),
         {:ok, first} <- baseline(fields) do
      {:ok, first, body}
    else
      _ -> error()
    end
  end

  defp result(4, h, "", _, session) do
    case h do
      %{"session" => field} when map_size(h) == 1 ->
        if matches?(field, session), do: {:ok, nil, ""}, else: error()

      _ when map_size(h) == 0 ->
        {:ok, nil, ""}

      _ ->
        error()
    end
  end

  defp result(_, _, _, _, _), do: error()

  defp session(field) do
    with [id, seconds] <- :binary.split(field, ";timeout="),
         true <- Regex.match?(~r/\A[A-Za-z0-9._+-]{1,64}\z/, id),
         {:ok, timeout} when timeout > 0 <- number(seconds, 3600) do
      {:ok, id, timeout}
    else
      _ -> :error
    end
  end

  defp matches?(field, {id, timeout}), do: field == id or session(field) == {:ok, id, timeout}

  defp baseline([]), do: {:ok, nil}

  defp baseline(["seq=" <> seq, "rtptime=" <> ticks]) do
    with {:ok, sequence} <- number(seq, 65_535),
         {:ok, time} <- number(ticks, 0xFFFF_FFFF) do
      {:ok, {sequence, time}}
    end
  end

  defp baseline(_), do: :error

  defp number(text, max) when byte_size(text) in 1..10 do
    case Integer.parse(text) do
      {n, ""} when n in 0..max//1 -> if Integer.to_string(n) == text, do: {:ok, n}, else: :error
      _ -> :error
    end
  end

  defp number(_, _), do: :error

  defp track(route), do: route.input["uri"] <> "/" <> route.input["track"]
  defp error, do: Schema.error("protocol_error")
end
