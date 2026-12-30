defmodule Wotex.Streams.SecureCamera.Route do
  @moduledoc false

  alias Wotex.Streams.Schema

  @derive {Inspect, only: []}
  @enforce_keys [:input, :address, :port, :leaf]
  defstruct @enforce_keys

  @type t :: %__MODULE__{
          input: map(),
          address: :inet.ip4_address(),
          port: 1..65_535,
          leaf: binary()
        }

  @doc "Checks the caller-supplied route without socket activity or credential access."
  @spec new(term()) :: {:ok, t()} | {:error, map()}
  def new(
        %{
          "uri" => "rtsps://" <> target,
          "track" => track,
          "ca_der" => ca,
          "certificate_sha256" => digest,
          "credentials" => credentials,
          "offer" => offer
        } = input
      )
      when map_size(input) == 6 and is_binary(target) and byte_size(target) <= 248 and
             is_binary(ca) and byte_size(ca) in 1..16_384 and is_binary(digest) and
             byte_size(digest) == 64 and
             is_function(credentials, 0) and offer in ["avp", "tls-interleaved"] do
    with [authority | path] when path != [] <- :binary.split(target, "/", [:global]),
         [host, text] <- :binary.split(authority, ":"),
         {:ok, address} <- address(host),
         true <- byte_size(text) in 1..5,
         {port, ""} when port in 1..65_535 <- Integer.parse(text),
         true <- Integer.to_string(port) == text,
         true <- segment?(track) and Enum.all?(path, &segment?/1),
         {:ok, leaf} <- Base.decode16(digest, case: :lower),
         true <- certificate?(ca) do
      {:ok, %__MODULE__{input: input, address: address, port: port, leaf: leaf}}
    else
      _ -> Schema.error("invalid_input")
    end
  end

  def new(_), do: Schema.error("invalid_input")

  defp segment?(s) when is_binary(s) and byte_size(s) in 1..64,
    do: Regex.match?(~r/\A[A-Za-z0-9][A-Za-z0-9._~=-]*\z/, s)

  defp segment?(_), do: false

  defp address(host) do
    with true <- Regex.match?(~r/\A[0-9.]{7,15}\z/, host),
         chars = :binary.bin_to_list(host),
         {:ok, {a, _, _, _} = address} when a in 1..223 <- :inet.parse_ipv4strict_address(chars),
         true <- :inet.ntoa(address) == chars do
      {:ok, address}
    else
      _ -> :error
    end
  end

  defp certificate?(der) do
    # The ASN.1 decoder can consume a prefix. Pin one complete DER value.
    cert = :public_key.pkix_decode_cert(der, :plain)
    :public_key.der_encode(:Certificate, cert) == der
  catch
    _, _ -> false
  end
end
