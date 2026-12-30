defmodule Wotex.Streams.LiveCamera.Wire do
  @moduledoc false

  alias Wotex.Streams.{RTSP.Message, Schema}

  @transport "RTP/AVP/TCP;unicast;interleaved=0-1"
  @range "npt=0.000-"

  @doc false
  @spec request(1..4, map(), String.t() | nil) :: nonempty_list()
  def request(seq, route, session) do
    uri = route["uri"]

    {method, target, headers} =
      case seq do
        1 -> {"DESCRIBE", uri, "Accept: application/sdp"}
        2 -> {"SETUP", uri <> route["track"], "Transport: " <> @transport}
        3 -> {"PLAY", uri, "Session: #{session}\r\nRange: " <> @range}
        4 -> {"TEARDOWN", uri, "Session: #{session}"}
      end

    [method, " ", target, " RTSP/1.0\r\nCSeq: ", to_string(seq), "\r\n", headers, "\r\n\r\n"]
  end

  @doc false
  @spec response(binary(), 1..4, map(), term()) :: :more | {:ok, term(), binary()} | {:error, map()}
  def response(bytes, seq, route, session) when byte_size(bytes) <= 8192 do
    case :binary.match(bytes, "\r\n\r\n") do
      :nomatch when byte_size(bytes) < 2048 ->
        :more

      {size, 4} when size <= 2044 ->
        <<head::binary-size(^size), "\r\n\r\n", body::binary>> = bytes
        if seq == 1, do: describe(head, body, route), else: control(head, body, seq, route, session)

      _ ->
        error()
    end
  end

  def response(_, _, _, _), do: error()

  defp describe(head, body, route) do
    with ["RTSP/1.0 200 OK" | lines] <- :binary.split(head, "\r\n", [:global]),
         {:ok, fields} <- fields(lines, %{}),
         "1" <- fields["cseq"],
         "application/sdp" <- fields["content-type"],
         true <- Map.get(fields, "content-base", route["uri"]) == route["uri"],
         {:ok, length} <- number(fields["content-length"], 4096),
         true <- length > 0 do
      cond do
        byte_size(body) < length -> :more
        byte_size(body) != length -> error()
        valid_sdp?(body, route["track"]) -> {:ok, nil, ""}
        true -> error()
      end
    else
      _ -> error()
    end
  end

  defp fields([], acc), do: {:ok, acc}

  defp fields([line | rest], acc) do
    with [key, value] <- :binary.split(line, ": "),
         name <- String.downcase(key, :ascii),
         true <- name in ~w(cseq content-base content-length content-type),
         false <- Map.has_key?(acc, name) do
      fields(rest, Map.put(acc, name, value))
    else
      _ -> error()
    end
  end

  defp valid_sdp?(bytes, track) do
    with [
           "v=0",
           origin,
           name,
           "c=IN IP4 127.0.0.1",
           "t=0 0",
           "m=video 0 RTP/AVP 96",
           "a=rtpmap:96 H264/90000",
           "a=fmtp:96 packetization-mode=0",
           "a=control:" <> ^track,
           ""
         ] <-
           :binary.split(bytes, "\r\n", [:global]),
         ["o=-", id, rev, "IN", "IP4", "127.0.0.1"] <- :binary.split(origin, " ", [:global]),
         {:ok, _} <- number(id, 0xFFFF_FFFF),
         {:ok, _} <- number(rev, 0xFFFF_FFFF) do
      Regex.match?(~r/\As=[ -~]{1,64}\z/, name)
    else
      _ -> false
    end
  end

  defp control(head, body, seq, route, session) do
    with {:ok, headers} <- Message.response(head <> "\r\n\r\n"),
         {text, fields} <- Map.pop(headers, "cseq"),
         true <- text == to_string(seq),
         true <- body == "" or seq == 3,
         {:ok, result} <- validate(seq, fields, route, session) do
      {:ok, result, body}
    else
      _ -> error()
    end
  end

  defp validate(2, %{"transport" => @transport, "session" => field} = fields, _, nil)
       when map_size(fields) == 2 do
    with [id, seconds] <- :binary.split(field, ";timeout="),
         true <- Regex.match?(~r/\A[A-Za-z0-9._+-]{1,64}\z/, id),
         {:ok, timeout} when timeout > 0 <- number(seconds, 3600) do
      {:ok, {id, timeout}}
    else
      _ -> error()
    end
  end

  defp validate(3, %{"session" => id, "range" => @range, "rtp-info" => info} = fields, route, id)
       when map_size(fields) == 3 do
    with ["url=" <> target, "seq=" <> seq, "rtptime=" <> ticks] <-
           :binary.split(info, ";", [:global]),
         true <- target == route["uri"] <> route["track"],
         {:ok, seq} <- number(seq, 65_535),
         {:ok, ticks} <- number(ticks, 0xFFFF_FFFF) do
      {:ok, {seq, ticks}}
    else
      _ -> error()
    end
  end

  defp validate(4, %{"session" => id} = fields, _, id) when map_size(fields) == 1, do: {:ok, nil}
  defp validate(_, _, _, _), do: error()

  defp number(text, max) when is_binary(text) and byte_size(text) in 1..10 do
    case Integer.parse(text) do
      {number, ""} when number in 0..max//1 ->
        if to_string(number) == text, do: {:ok, number}, else: error()

      _ ->
        error()
    end
  end

  defp number(_, _), do: error()

  @doc false
  @spec packet(binary()) ::
          :more | {:ok, :rtp | :rtcp, nonempty_binary(), binary()} | {:error, Wotex.Streams.error()}
  def packet(bytes), do: packet(bytes, 1200)

  @doc false
  @spec packet(binary(), 1200 | 1500) ::
          :more | {:ok, :rtp | :rtcp, nonempty_binary(), binary()} | {:error, Wotex.Streams.error()}
  def packet(<<36, channel, size::16, rest::binary>>, max)
      when (channel == 0 and size >= 13 and size <= max) or
             (channel == 1 and size >= 1 and size <= max) do
    case rest do
      <<value::binary-size(^size), tail::binary>> ->
        {:ok, if(channel == 0, do: :rtp, else: :rtcp), value, tail}

      _ ->
        :more
    end
  end

  def packet(<<>>, _), do: :more
  def packet(<<36>>, _), do: :more

  def packet(<<36, channel, rest::binary>>, _) when channel in [0, 1] and byte_size(rest) < 2,
    do: :more

  def packet(_, _), do: error()

  defp error, do: Schema.error("protocol_error")
end
