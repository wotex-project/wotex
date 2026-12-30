defmodule Wotex.Streams.SecureCamera.Media do
  @moduledoc false

  alias Wotex.Streams.Schema

  @doc "Checks packet structure without assembling fragments."
  @spec payload?(binary()) :: boolean()
  def payload?(<<0::1, _::2, type::5, _::binary>>) when type in 1..23, do: true

  def payload?(<<0::1, nri::2, 24::5, units::binary>>), do: aggregate(units, nri, -1, 32)

  def payload?(<<0::1, _::2, 28::5, start_stop::2, 0::1, type::5, _, _::binary>>)
      when start_stop != 3 and type in 1..23,
      do: true

  def payload?(_), do: false

  defp aggregate("", expected, expected, _), do: true

  defp aggregate(<<size::16, unit::binary-size(size), rest::binary>>, expected, seen, left)
       when left > 0 do
    case unit do
      <<0::1, nri::2, type::5, _::binary>> when type in 1..23 ->
        aggregate(rest, expected, max(nri, seen), left - 1)

      _ ->
        false
    end
  end

  defp aggregate(_, _, _, _), do: false

  @doc "Checks the current source and the local receipt order of a sender report."
  @spec report(map(), binary(), map()) :: {:ok, map()} | {:error, map()}
  def report(
        %{handle: h} = state,
        <<0x80, 200, 6::16, ssrc::32, ntp::64, ticks::32, count::32, octets::32>>,
        receipt
      ) do
    at = String.to_integer(receipt["monotonic_us"])

    cond do
      ssrc != h.source["ssrc"] ->
        Schema.error("protocol_error")

      at > state.time or (h.last != nil and at < h.last) ->
        Schema.error("clock_lost")

      h.report != nil and ntp <= h.report.ntp ->
        {:ok, %{state | handle: %{h | last: at}}}

      true ->
        report = %{ntp: ntp, ticks: ticks, at: at, packet_count: count, octets: octets}
        {:ok, %{state | handle: %{h | report: report, last: at}}}
    end
  end

  def report(_, _, _), do: Schema.error("protocol_error")
end
