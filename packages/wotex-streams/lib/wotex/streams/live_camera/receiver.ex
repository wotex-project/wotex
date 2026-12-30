defmodule Wotex.Streams.LiveCamera.Receiver do
  @moduledoc false
  @behaviour Wotex.Streams.Binding

  alias Wotex.Streams.{Authority, Binding, Delivery, Ledger, Schema, Worker}
  alias Wotex.Streams.RTP.Packet
  alias Wotex.Streams.SecureCamera.{Media, Route}

  @peer <<0::128>>
  @max 18_446_744_073_709_551_615

  @impl Binding
  def prepare({producer, token, route}, _, _) do
    {:ok,
     %{
       producer: producer,
       camera_token: token,
       source: source(route),
       sequence: nil,
       ticks: nil,
       report: nil,
       last: nil
     }}
  end

  defp source(%Route{}), do: %{"peer" => @peer, "protected" => true, "ssrc" => nil}
  defp source(route), do: Map.put(route, "peer", @peer)

  @impl Binding
  def open(handle, _, context) do
    case request(handle, "open", context) do
      :ok -> {:ok, handle}
      {:ok, ssrc} -> {:ok, put_in(handle, [:source, "ssrc"], ssrc)}
      error -> error
    end
  end

  @impl Binding
  def control(handle, original, context) do
    with :ok <- request(handle, original["operation"], context) do
      {:ok, Ledger.result(context.status, original, "reported", nil)}
    end
  end

  @impl Binding
  def status(_, context), do: {:ok, context.status}

  @impl Binding
  def close(handle, context) do
    with :ok <- request(handle, "close", context) do
      {:ok, Ledger.result(context.status, context.original, "closed", nil)}
    end
  end

  @impl Binding
  def send_frame(_, _, _), do: Schema.error("unsupported_operation")

  defp request(h, op, context) do
    GenServer.call(h.producer, {h.camera_token, op, context.deadline_us}, 5100)
  catch
    :exit, _ -> Schema.error("source_lost")
  end

  @doc false
  @spec credit(map(), :ack | :release) :: :ok
  def credit(%{handle: %{camera_token: token, producer: pid}} = state, reason) do
    limits = state.options.limits
    cap = if state.handle.source["protected"], do: 23_808, else: 19_008
    maximum = min(cap, min(limits["max_stream_queue_bytes"], limits["max_total_queue_bytes"]))

    free =
      if map_size(state.pending) < min(16, limits["max_pending_events"]),
        do: maximum - state.bytes,
        else: 0

    send(pid, {:credit, token, reason, free})
    :ok
  end

  def credit(_, _), do: :ok

  @doc false
  @spec receive_item(map(), term()) :: {:ok, map()} | {:error, map()}
  def receive_item(_, {:lost, code}), do: Schema.error(code)

  def receive_item(%{status: %{"state" => "active"}} = state, {kind, bytes, receipt, first}) do
    deadline = Worker.now() + state.options.limits["guard_poll_ms"] * 1000

    with {:ok, checked} <- Authority.check(state, "receive", deadline, nil, 0),
         {:ok, next} <- deliver(checked, kind, bytes, receipt, first) do
      credit(next, :ack)
      {:ok, next}
    end
  end

  def receive_item(state, _), do: {:ok, state}

  defp deliver(%{handle: %{source: %{"protected" => true}}} = state, :rtcp, bytes, receipt, _),
    do: Media.report(state, bytes, receipt)

  defp deliver(state, :rtcp, bytes, receipt, _) do
    [stream] = state.status["streams"]
    packet = {:packet, :rtcp, bytes, @peer, stream["stream_epoch"], receipt}

    case Packet.read(state, packet) do
      {:report, _, handle} -> {:ok, %{state | handle: handle}}
      {:error, _} = error -> error
    end
  end

  defp deliver(
         state,
         :rtp,
         <<0x80, _::1, 96::7, seq::16, ticks::32, ssrc::32, payload::binary>>,
         receipt,
         first
       ) do
    h = state.handle
    at = String.to_integer(receipt["monotonic_us"])
    [stream] = state.status["streams"]

    with true <- ssrc == h.source["ssrc"] and baseline?(h.source, first, seq, ticks),
         true <- allowed_payload?(h.source, payload),
         true <- at <= state.time and (h.last == nil or at >= h.last),
         {:ok, sequence, step} <- extend(seq, h.sequence, 65_536, 3000),
         {:ok, timestamp, _} <- extend(ticks, h.ticks, 4_294_967_296, 900_000) do
      frame = %{
        "stream_id" => stream["stream_id"],
        "stream_epoch" => stream["stream_epoch"],
        "sequence" => to_string(sequence),
        "source_ticks" => to_string(timestamp),
        "received_at" => receipt,
        "payload" => :binary.copy(payload),
        "flags" => if(step > 1, do: ["discontinuity"], else: [])
      }

      handle = %{
        h
        | sequence: sequence,
          ticks: timestamp,
          last: at,
          report: current(h.report, state.time)
      }

      with {:ok, target} <- Delivery.admit(state, frame, :receive) do
        {:ok, Delivery.accept(%{state | handle: handle}, target, frame, :receive)}
      end
    else
      :repeat -> {:ok, Delivery.duplicate(state, stream)}
      :older -> {:ok, state}
      {:error, _} = error -> error
      _ -> Schema.error("protocol_error")
    end
  end

  defp deliver(_, _, _, _, _), do: Schema.error("protocol_error")

  defp baseline?(_, nil, _, _), do: true

  # RFC 2326 `12.33 maps rtptime to the range origin. The first
  # sequence is exact but its packet can have a different timestamp.
  defp baseline?(%{"protected" => true}, {seq, origin}, seq, ticks) do
    distance = abs(origin - ticks)
    min(distance, 4_294_967_296 - distance) <= 900_000
  end

  defp baseline?(_, first, seq, ticks), do: first == {seq, ticks}

  defp allowed_payload?(%{"protected" => true}, bytes), do: Media.payload?(bytes)
  defp allowed_payload?(_, <<0::1, _::2, nal::5, _::binary>>) when nal in 1..23, do: true
  defp allowed_payload?(_, _), do: false

  defp current(%{at: at} = report, now) when now - at < 5_000_000, do: report
  defp current(_, _), do: nil

  defp extend(value, nil, _, _), do: {:ok, value, 1}

  defp extend(value, previous, modulus, maximum) do
    step = Integer.mod(value - previous, modulus)

    cond do
      modulus == 65_536 and step == 0 -> :repeat
      modulus == 65_536 and step > 32_768 -> :older
      step > maximum -> Schema.error("protocol_error")
      previous + step > @max -> Schema.error("capacity")
      true -> {:ok, previous + step, step}
    end
  end
end
