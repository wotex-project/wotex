defmodule Wotex.Streams.RTP do
  @moduledoc """
  Reads RTP packets that you received or recorded.

  1. `install/4` makes the options for a session. Add them to `Wotex.Streams.Session.child_spec/1`.
  2. Open and start the session with control messages.
  3. Give each packet to `ingest/6`. Only the producer of the session can do this.

  You receive the packets, separate RTP from other data and measure when they arrive. The README has a
  complete example.

  Packets must follow RFC 3550 and must not be encrypted. **Encrypted packets are not recognised**; their
  contents would look like normal data. RTP also does not show who sent a packet. This module does not decode
  sound or video.
  """

  alias Wotex.Streams.{Descriptor, Schema, Session}
  alias Wotex.Streams.RTP.Receiver

  @schema Path.expand("../../../priv/schemas/rtp.json", __DIR__)
  @vector Path.expand("../../../priv/vectors/rtp.json", __DIR__)
  @external_resource @schema
  @external_resource @vector
  @bytes File.read!(@schema)
  @rules JSON.decode!(@bytes)
  @id @rules["id"]
  @sources ~w(rtp/packet.ex rtp/receiver.ex)
  for source <- @sources do
    @external_resource Path.join(__DIR__, source)
  end

  @implementation [
    File.read!(__ENV__.file) | Enum.map(@sources, &File.read!(Path.join(__DIR__, &1)))
  ]
  ref = fn name, bytes ->
    %{
      "id" => if(name == "", do: @id, else: @id <> ":" <> name),
      "version" => @rules["version"],
      "sha256" => :crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)
    }
  end

  @contracts ~w(parameter_schema security_contract timing_contract resource_contract lifecycle_contract)
  @registration Map.take(@rules, ~w(directions operations roles))
                |> Map.merge(Map.new(@contracts, &{&1, ref.(&1, @bytes)}))
                |> Map.merge(%{
                  "profile" => ref.("", @bytes),
                  "implementation_ref" => ref.("implementation", @implementation),
                  "vector_ref" => ref.("vectors", File.read!(@vector)),
                  "format_contracts" => [ref.("opaque", @bytes)]
                })
  @format hd(@registration["format_contracts"])
  @profile_ref @registration["profile"]
  @role hd(@registration["roles"])
  @rate @rules["timing_contract"]["rate"]
  @maximum @rules["resource_contract"]["max_payload_bytes"]

  @typedoc "A versioned reference with a scheme-qualified identifier and SHA-256 digest."
  @type reference_map :: %{required(<<_::16, _::_*8>>) => <<_::40, _::_*8>>}
  @typedoc "Closed registration containing exact references and nonempty sets."
  @type registration :: %{
          required(<<_::40, _::_*8>>) =>
            reference_map() | nonempty_list(<<_::32, _::_*8>> | reference_map())
        }

  @doc "Returns exact public references for comparison with the consumer's pinned registration."
  @spec registration() :: registration()
  def registration, do: @registration

  @doc """
  Validates the pin, one receive track and a private map with string keys
  `ssrc`, `peer` (16 bytes) and `cname` (1 to 64 bytes). Returns the binding
  and profile options. Keep those options private.
  """
  @spec install(term(), term(), term(), term()) :: {:ok, map()} | {:error, Wotex.Streams.error()}
  def install(pin, descriptor, limits, parameters) do
    with :ok <- check_pin(pin),
         {:ok, d} <- Descriptor.new(descriptor, limits),
         :ok <- track(d),
         :ok <- source(parameters) do
      {:ok, %{binding: {Receiver, {pin, parameters}}, profile: profile(d)}}
    end
  end

  @doc """
  Offers a complete `:rtp` or `:rtcp` datagram and its WST.01 receipt.
  An accepted RTP packet delivers one opaque frame against session credit
  and returns marker, missing count and the current sender report, if any.
  RTCP returns only untrusted protocol information. No packets are retried.
  """
  @spec ingest(term(), term(), term(), term(), term(), term()) :: Session.reply()
  def ingest(session, kind, packet, peer, epoch, receipt) do
    Session.ingest(session, {:packet, kind, packet, peer, epoch, receipt})
  end

  @doc false
  @spec check(map()) :: :ok | {:error, Wotex.Streams.error()}
  def check(%{binding: {Receiver, {pin, params}}, descriptor: d, profile: p}) do
    with :ok <- check_pin(pin), :ok <- track(d), :ok <- source(params) do
      if p === profile(d), do: :ok, else: Schema.error("unsupported_profile")
    end
  end

  def check(%{binding: {Receiver, _}}), do: Schema.error("unsupported_profile")
  def check(%{descriptor: %{"profile" => %{"id" => @id}}}), do: Schema.error("unsupported_profile")
  def check(_), do: :ok

  defp profile(d) do
    %{descriptor: d, operations: @registration["operations"] -- ["renew"], flags: ["discontinuity"]}
  end

  defp check_pin(pin) when pin === @registration, do: :ok
  defp check_pin(%{"profile" => %{"id" => @id}}), do: Schema.error("stale_basis")
  defp check_pin(_), do: Schema.error("unsupported_profile")

  defp track(%{"profile" => ref}) when ref !== @profile_ref,
    do: Schema.error("unsupported_profile")

  defp track(%{
         "direction" => "receive",
         "requires" => [],
         "tracks" => [
           %{
             "role" => @role,
             "format_ref" => @format,
             "maximum_frame_bytes" => @maximum,
             "clock" => %{"rate_n" => @rate, "rate_d" => 1}
           }
         ]
       }),
       do: :ok

  defp track(_), do: Schema.error("unsupported_format")

  defp source(%{"ssrc" => ssrc, "peer" => <<_::128>>, "cname" => name} = p)
       when map_size(p) == 3 and is_integer(ssrc) and ssrc in 0..4_294_967_295 and
              is_binary(name) and byte_size(name) in 1..64,
       do: :ok

  defp source(_), do: Schema.error("invalid_input")
end
