defmodule Wotex.Streams.Sendspin.Packet do
  @moduledoc false

  alias Wotex.Streams.Schema

  @external_resource Path.expand("../../../../priv/schemas/sendspin.json", __DIR__)
  @rules JSON.decode!(File.read!(@external_resource))
  @maximum @rules["resource_contract"]["max_packet_bytes"]
  @payload @rules["resource_contract"]["max_payload_bytes"]
  @timing @rules["timing_contract"]
  @chunk @timing["chunk_us"]
  @max_step @timing["max_sequence_step"]
  @age @timing["max_age_us"]
  @horizon @timing["max_projection_us"]
  @saturated @timing["saturated_send_ahead"]
  @identity ~r/\A[0-9a-f]{32}\z/

  @doc false
  @spec id?(term()) :: boolean()
  def id?(id), do: is_binary(id) and byte_size(id) == 32 and Regex.match?(@identity, id)

  @doc false
  @spec validate(term(), map()) :: :ok | {:error, map()}
  def validate({:sendspin, body, connection, epoch, receipt}, limits)
      when is_binary(body) and byte_size(body) <= @maximum do
    with true <- id?(connection) and id?(epoch),
         {:ok, _} <- Schema.validate("receipt", receipt, limits) do
      :ok
    else
      _ -> Schema.error("invalid_input")
    end
  end

  def validate(_, _), do: Schema.error("invalid_input")

  @doc false
  @spec read(map(), tuple()) :: {:ok, map()} | :duplicate | {:error, map()}
  def read(state, {:sendspin, body, connection, epoch, receipt}) do
    [stream] = state.status["streams"]
    at = String.to_integer(receipt["monotonic_us"])
    previous = state.handle.previous

    cond do
      connection != state.handle.connection -> Schema.error("stale_basis")
      epoch != stream["stream_epoch"] -> Schema.error("stale_epoch")
      receipt["clock_epoch"] != state.options.clock_epoch -> Schema.error("clock_lost")
      stale?(at, state.time) -> Schema.error("deadline")
      previous != nil and at < previous.at -> Schema.error("original_retired")
      true -> chunk(body, stream, receipt, at, previous)
    end
  end

  defp stale?(at, now), do: at > now or now - at > @age

  defp chunk(
         <<4, ticks::signed-big-64, ahead::unsigned-big-32, pcm::binary-size(@payload)>>,
         stream,
         receipt,
         at,
         previous
       )
       when ticks >= 0 do
    with {:ok, sequence} <- sequence(previous, ticks) do
      frame = %{
        "stream_id" => stream["stream_id"],
        "stream_epoch" => stream["stream_epoch"],
        "sequence" => Integer.to_string(sequence),
        "source_ticks" => Integer.to_string(ticks),
        "received_at" => receipt,
        "flags" => [],
        "payload" => :binary.copy(pcm)
      }

      {:ok, %{frame: frame, ticks: ticks, ahead: ahead, at: at, sequence: sequence}}
    end
  end

  defp chunk(_, _, _, _, _), do: Schema.error("protocol_error")

  defp sequence(nil, _), do: {:ok, 1}
  defp sequence(%{ticks: ticks}, ticks), do: :duplicate
  defp sequence(%{ticks: last}, ticks) when ticks < last, do: Schema.error("original_retired")

  defp sequence(previous, ticks) do
    delta = ticks - previous.ticks

    if rem(delta, @chunk) == 0 and div(delta, @chunk) <= @max_step,
      do: {:ok, previous.sequence + div(delta, @chunk)},
      else: Schema.error("protocol_error")
  end

  @doc false
  @spec timing(map(), map(), integer()) :: {:ok, map()} | {:error, map()}
  def timing(state, chunk, play) do
    previous = state.handle.previous

    cond do
      previous != nil and play <= previous.play -> Schema.error("clock_lost")
      play - state.time > @horizon -> Schema.error("clock_lost")
      play <= state.time or stale?(chunk.at, state.time) -> Schema.error("deadline")
      true -> {:ok, result(chunk, play)}
    end
  end

  defp result(chunk, play) do
    %{
      "timestamp_us" => Integer.to_string(chunk.ticks),
      "play_time_us" => Integer.to_string(play),
      "send_ahead_us" => unless(chunk.ahead in @saturated, do: Integer.to_string(chunk.ahead))
    }
  end
end
