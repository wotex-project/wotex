defmodule Wotex.Streams.SecureCamera.Presentation do
  @moduledoc false

  alias Wotex.Streams.SecureCamera.Route

  @doc "Requires one exact media offer with a local control segment."
  @spec valid?(binary(), Route.t()) :: boolean()
  def valid?(body, route) do
    with ["v=0", origin, title, "c=IN IP4 0.0.0.0", "t=0 0" | media] <-
           :binary.split(body, "\r\n", [:global]),
         true <- origin?(origin, route.address),
         true <- Regex.match?(~r/\As=[ -~]{1,64}\z/, title),
         {:ok, ["a=control:" <> control, "a=rtpmap:96 H264/90000", format, ""]} <-
           offer(route.input["offer"], media) do
      control == route.input["track"] and format?(format)
    else
      _ -> false
    end
  end

  defp origin?(origin, address) do
    case Regex.run(~r/\Ao=- [0-9]{1,20} [0-9]{1,20} IN IP4 ([0-9.]{7,15})\z/, origin) do
      [_, ip] -> ip == "127.0.0.1" or :binary.bin_to_list(ip) == :inet.ntoa(address)
      _ -> false
    end
  end

  defp offer("avp", ["m=video 0 RTP/AVP 96" | lines]), do: {:ok, lines}

  # This server also advertises separate secure media. The caller selected
  # only TLS interleaving. Never parse keys or use a separate media path.
  defp offer(
         "tls-interleaved",
         ["m=video 0 RTP/SAVP 96", "a=key-mgmt:mikey " <> data | lines]
       )
       when byte_size(data) in 4..1536 and rem(byte_size(data), 4) == 0 do
    if Regex.match?(~r/\A[A-Za-z0-9+\/]+={0,2}\z/, data), do: {:ok, lines}, else: :error
  end

  defp offer(_, _), do: :error

  defp format?("a=fmtp:96 packetization-mode=1"), do: true

  defp format?("a=fmtp:96 packetization-mode=1; profile-level-id=" <> rest) do
    with <<profile::binary-size(6), "; sprop-parameter-sets=", sets::binary>> <- rest,
         {:ok, id} <- Base.decode16(profile, case: :mixed),
         [sps, pps] <- :binary.split(sets, ",", [:global]),
         {:ok, <<0::1, _::2, 7::5, ^id::binary-size(3), _::binary>>} <- parameter(sps),
         {:ok, <<0::1, _::2, 8::5, _, _::binary>>} <- parameter(pps) do
      true
    else
      _ -> false
    end
  end

  defp format?(_), do: false

  defp parameter(encoded) when byte_size(encoded) in 4..1024, do: Base.decode64(encoded)
  defp parameter(_), do: :error
end
