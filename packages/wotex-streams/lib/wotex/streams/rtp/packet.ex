defmodule Wotex.Streams.RTP.Packet do
  @moduledoc false

  alias Wotex.Streams.Schema

  @external_resource Path.expand("../../../../priv/schemas/rtp.json", __DIR__)
  @rules JSON.decode!(File.read!(@external_resource))
  @timing @rules["timing_contract"]
  @payload_type hd(@rules["format_contracts"])["payload_type"]
  @maximum @rules["resource_contract"]["max_packet_bytes"]
  @max_sequence @timing["max_sequence_step"]
  @max_ticks @timing["max_timestamp_step"]
  @ttl @timing["report_ttl_us"]
  @age @timing["max_age_us"]
  @max 18_446_744_073_709_551_615

  @doc false
  @spec validate(term(), map()) :: :ok | {:error, map()}
  def validate({:packet, kind, packet, <<_::128>>, epoch, receipt}, limits)
      when kind in [:rtp, :rtcp] and is_binary(packet) and byte_size(packet) <= @maximum and
             is_binary(epoch) and byte_size(epoch) == 32 do
    with {:ok, _} <- Schema.validate("receipt", receipt, limits), do: :ok
  end

  def validate(_, _), do: Schema.error("invalid_input")

  @doc false
  @spec read(map(), tuple()) ::
          {:media, map(), map(), map()} | {:report, map(), map()} | :duplicate | {:error, map()}
  def read(state, {:packet, kind, bytes, peer, epoch, receipt}) do
    [stream] = state.status["streams"]
    h = state.handle
    at = String.to_integer(receipt["monotonic_us"])

    cond do
      h.source["peer"] != peer -> Schema.error("stale_basis")
      stream["stream_epoch"] != epoch -> Schema.error("stale_epoch")
      receipt["clock_epoch"] != state.options.clock_epoch -> Schema.error("clock_lost")
      at > state.time or state.time - at > @age -> Schema.error("deadline")
      h.last != nil and at < h.last -> Schema.error("original_retired")
      kind == :rtcp -> report(bytes, %{h | last: at})
      true -> media(bytes, %{h | last: at}, stream, receipt, state.time)
    end
  end

  defp media(
         <<0x80, marker::1, pt::7, seq::16, ticks::32, ssrc::32, payload::binary>>,
         h,
         stream,
         receipt,
         now
       )
       when byte_size(payload) > 0 do
    with :ok <- identity(h.source, ssrc, pt),
         {:ok, sequence, missing} <- extend(seq, h.sequence, 65_536, @max_sequence),
         {:ok, timestamp, _} <- extend(ticks, h.ticks, 4_294_967_296, @max_ticks) do
      frame = %{
        "stream_id" => stream["stream_id"],
        "stream_epoch" => stream["stream_epoch"],
        "sequence" => Integer.to_string(sequence),
        "source_ticks" => Integer.to_string(timestamp),
        "received_at" => receipt,
        "payload" => :binary.copy(payload),
        "flags" => if(missing > 0, do: ["discontinuity"], else: [])
      }

      result = %{"marker" => marker == 1, "missing" => missing, "report" => current(h.report, now)}
      {:media, frame, result, %{h | sequence: sequence, ticks: timestamp}}
    end
  end

  defp media(_, _, _, _, _), do: Schema.error("protocol_error")

  defp identity(%{"ssrc" => ssrc}, ssrc, @payload_type), do: :ok
  defp identity(%{"ssrc" => ssrc}, ssrc, _), do: Schema.error("unsupported_format")
  defp identity(_, _, _), do: Schema.error("stale_basis")

  defp extend(value, nil, _, _), do: {:ok, value, 0}

  defp extend(value, previous, modulus, maximum) do
    step = Integer.mod(value - previous, modulus)

    cond do
      modulus == 65_536 and step == 0 -> :duplicate
      modulus == 65_536 and step > 32_768 -> Schema.error("original_retired")
      step > maximum -> Schema.error("protocol_error")
      previous + step > @max -> Schema.error("capacity")
      true -> {:ok, previous + step, step - 1}
    end
  end

  defp report(
         <<0x80, 200, 6::16, ssrc::32, ntp::64, ticks::32, count::32, octets::32, 0x81, 202,
           words::16, ssrc::32, 1, n, cname::binary-size(n), 0, pad::binary>>,
         h
       ) do
    cond do
      byte_size(pad) != Integer.mod(1 - n, 4) or pad != :binary.copy(<<0>>, byte_size(pad)) ->
        Schema.error("protocol_error")

      words * 4 != 7 + n + byte_size(pad) ->
        Schema.error("protocol_error")

      ssrc != h.source["ssrc"] or cname != h.source["cname"] ->
        Schema.error("stale_basis")

      h.report != nil and ntp <= h.report.ntp ->
        Schema.error("original_retired")

      true ->
        data = %{
          "ntp" => Integer.to_string(ntp),
          "rtp_ticks" => Integer.to_string(ticks),
          "packet_count" => Integer.to_string(count),
          "octet_count" => Integer.to_string(octets),
          "clock_trust" => "unknown"
        }

        {:report, data, %{h | report: %{ntp: ntp, at: h.last, data: data}}}
    end
  end

  defp report(_, _), do: Schema.error("protocol_error")

  defp current(%{at: at, data: data}, now) when now - at < @ttl, do: data
  defp current(_, _), do: nil
end
