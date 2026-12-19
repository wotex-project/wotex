defmodule Wotex.Streams.RTSP.Transcript do
  @moduledoc false

  alias Wotex.Streams.RTSP.Message
  alias Wotex.Streams.Schema

  @external_resource Path.expand("../../../../priv/schemas/rtsp.json", __DIR__)
  @rules JSON.decode!(File.read!(@external_resource))
  @transport hd(@rules["format_contracts"])["transport"]
  @range hd(@rules["format_contracts"])["range"]
  @max_cseq @rules["resource_contract"]["max_cseq"]
  @paths @rules["lifecycle_contract"]["paths"]

  @doc false
  @spec review(term(), map(), map()) ::
          {:ok, Wotex.Streams.RTSP.report()} | {:error, Wotex.Streams.error()}
  def review(pairs, approval, limits) when is_list(pairs) do
    case Enum.find(@paths, &(length(&1) == length(pairs))) do
      nil -> error()
      path -> run(path, pairs, approval, limits)
    end
  end

  def review(_, _, _), do: Schema.error("invalid_input")

  defp run(path, pairs, approval, limits) do
    basis = %{
      uri: approval["uri"],
      track: approval["uri"] <> approval["track"],
      epoch: approval["clock_epoch"],
      limits: limits
    }

    initial = %{next: nil, session: nil, timeout: nil, first: nil, sent: nil, received: nil}

    with {:ok, final} <- walk(path, pairs, basis, initial) do
      {:ok,
       %{
         "format" => "wotex.stream.rtsp.review@1",
         "commands" => path,
         "timeout_seconds" => final.timeout,
         "delivery" => "not_established",
         "remote_tail" => "unknown",
         "clock_trust" => "unknown"
       }}
    end
  end

  defp walk([], [], _, state), do: {:ok, state}

  defp walk([method | methods], [pair | pairs], basis, state) do
    with {:ok, next} <- exchange(method, pair, basis, state) do
      walk(methods, pairs, basis, next)
    end
  end

  defp exchange(
         method,
         %{
           "sent_at" => sent,
           "received_at" => received,
           "request" => request,
           "response" => response
         } = pair,
         basis,
         state
       )
       when map_size(pair) == 4 do
    target = if method == "SETUP", do: basis.track, else: basis.uri

    with {:ok, start} <- instant(sent, basis),
         {:ok, finish} <- instant(received, basis),
         {:ok, outgoing} <- Message.request(request, method, target),
         {:ok, incoming} <- Message.response(response),
         {:ok, sequence} <- sequence(outgoing, incoming, state.next),
         {:ok, next} <-
           fields(method, Map.delete(outgoing, "cseq"), Map.delete(incoming, "cseq"), basis, state),
         :ok <- timing(method, start, finish, basis.limits, next) do
      {:ok,
       %{next | next: sequence + 1, first: state.first || start, sent: start, received: finish}}
    end
  end

  defp exchange(_, _, _, _), do: Schema.error("invalid_input")

  defp instant(receipt, basis) do
    with {:ok, checked} <- Schema.validate("receipt", receipt, basis.limits) do
      if checked["clock_epoch"] == basis.epoch,
        do: {:ok, String.to_integer(checked["monotonic_us"])},
        else: Schema.error("clock_lost")
    end
  end

  # Demand a complete reply before the previous idle window closes.
  # SETUP itself does not have a previous request.
  defp timing(method, start, finish, limits, state) do
    first = state.first || start
    previous = state.sent || start
    duration = limits[window(method)] * 1000

    cond do
      start < (state.received || start) or finish < start -> Schema.error("clock_lost")
      finish - start >= duration -> Schema.error("deadline")
      finish - first >= limits["max_lease_ms"] * 1000 -> Schema.error("deadline")
      finish - previous >= state.timeout * 1_000_000 -> Schema.error("deadline")
      true -> :ok
    end
  end

  defp window("SETUP"), do: "startup_ms"
  defp window("TEARDOWN"), do: "cleanup_ms"
  defp window(_), do: "control_ms"

  defp sequence(%{"cseq" => text}, %{"cseq" => text}, expected) do
    with {:ok, n} <- number(text, 1..@max_cseq),
         true <- is_nil(expected) or n == expected do
      {:ok, n}
    else
      _ -> error()
    end
  end

  defp sequence(_, _, _), do: error()

  defp fields(
         "SETUP",
         %{"transport" => a} = request,
         %{"session" => session, "transport" => b} = response,
         _,
         state
       )
       when map_size(request) == 1 and map_size(response) == 2 do
    if a == @transport and b == @transport,
      do: session(session, state),
      else: Schema.error("unsupported_profile")
  end

  defp fields(
         "PLAY",
         %{"session" => id, "range" => @range} = request,
         %{"session" => id, "range" => @range, "rtp-info" => info} = response,
         basis,
         %{session: id} = state
       )
       when map_size(request) == 2 and map_size(response) == 3 do
    with :ok <- rtp_info(info, basis.track), do: {:ok, state}
  end

  defp fields(method, %{"session" => id} = request, request, _, %{session: id} = state)
       when method in ["PAUSE", "TEARDOWN"] and map_size(request) == 1,
       do: {:ok, state}

  defp fields(_, _, _, _, _), do: error()

  defp session(field, state) do
    with [id, seconds] <- :binary.split(field, ";timeout="),
         true <- Regex.match?(~r/\A[A-Za-z0-9._+-]{1,64}\z/, id),
         {:ok, timeout} <- number(seconds, 1..3600) do
      {:ok, %{state | session: id, timeout: timeout}}
    else
      _ -> error()
    end
  end

  defp rtp_info(value, track) do
    case :binary.split(value, ";", [:global]) do
      ["url=" <> url, "seq=" <> seq, "rtptime=" <> time] ->
        check_info(url, track, seq, time)

      _ ->
        error()
    end
  end

  defp check_info(url, track, _, _) when url != track, do: Schema.error("stale_basis")

  defp check_info(_, _, seq, time) do
    with {:ok, _} <- number(seq, 0..65_535),
         {:ok, _} <- number(time, 0..4_294_967_295),
         do: :ok
  end

  defp number(text, range) when byte_size(text) in 1..10 do
    case Integer.parse(text) do
      {n, ""} ->
        if n in range and Integer.to_string(n) == text, do: {:ok, n}, else: error()

      _ ->
        error()
    end
  end

  defp number(_, _), do: error()

  defp error, do: Schema.error("protocol_error")
end
