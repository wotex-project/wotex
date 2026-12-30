defmodule Wotex.Streams.LiveCamera do
  @moduledoc """
  A single-track, loopback RTSP camera. Each received frame is one opaque H.264
  NAL unit carried in one RTP packet. Delivery makes no picture or clock claim.

  Pin `registration/0` before selecting a camera. Supply the private route to
  `install/4`, and use `basis/2` as the exact reference in the session guard.
  Start one temporary producer with `child_spec/1` and pass its pid as the
  session producer. Only an authorized open connects. Release each frame token
  and close even after stopping. Reopening requires a new producer and epochs.
  """

  alias Wotex.Streams.{Descriptor, Schema}
  alias Wotex.Streams.LiveCamera.{Producer, Receiver}

  @schema Path.expand("../../../priv/schemas/live-camera.json", __DIR__)
  @vector Path.expand("../../../priv/vectors/live-camera.json", __DIR__)
  @external_resource @schema
  @external_resource @vector
  @bytes File.read!(@schema)
  @rules JSON.decode!(@bytes)
  @id @rules["id"]
  @sources ~w(live_camera/producer.ex live_camera/wire.ex live_camera/receiver.ex rtsp/message.ex rtp/packet.ex)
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
                  "format_contracts" => [ref.("h264", @bytes)]
                })
  @format hd(@registration["format_contracts"])
  @profile_ref @registration["profile"]
  @role hd(@registration["roles"])
  @rate @rules["timing_contract"]["rate"]
  @maximum @rules["resource_contract"]["max_payload_bytes"]

  @doc "Returns the exact registration, including the implementation and vector digests."
  @spec registration() :: Wotex.Streams.RTP.registration()
  def registration, do: @registration

  @doc "Returns the private guard identity of a validated descriptor and camera route."
  @spec basis(map(), map()) :: binary()
  def basis(descriptor, route),
    do: :crypto.hash(:sha256, :erlang.term_to_binary({descriptor, route}, [:deterministic]))

  @doc "Admits an exact pinned receiver without opening a socket or starting a process."
  @spec install(term(), term(), term(), term()) :: {:ok, map()} | {:error, Wotex.Streams.error()}
  def install(pin, descriptor, limits, route) do
    with :ok <- check_pin(pin),
         {:ok, descriptor} <- Descriptor.new(descriptor, limits),
         :ok <- track(descriptor),
         {:ok, _} <- endpoint(route) do
      {:ok, %{binding: {Receiver, {pin, route}}, profile: profile(descriptor)}}
    end
  end

  @doc "Returns a dormant producer specification for exactly `%{owner: pid, id: descriptor_id}`."
  @spec child_spec(term()) :: Supervisor.child_spec()
  def child_spec(options) do
    %{
      id: make_ref(),
      start: {Producer, :start_link, [options]},
      restart: :temporary,
      shutdown: 1000
    }
  end

  @doc false
  @spec check(map()) :: :ok | {:error, map()}
  def check(%{binding: {Receiver, {pin, route}}} = o) do
    with {:ok, installed} <- install(pin, o.descriptor, o.limits, route),
         true <- installed.profile === o.profile,
         true <- o.basis === basis(o.descriptor, route),
         true <- o.producer not in [o.owner, o.receiver] do
      :ok
    else
      false -> Schema.error("stale_basis")
      error -> error
    end
  end

  def check(%{binding: {Receiver, _}}), do: Schema.error("unsupported_profile")
  def check(%{descriptor: %{"profile" => %{"id" => @id}}}), do: Schema.error("unsupported_profile")
  def check(_), do: :ok

  @doc false
  @spec attach(map()) :: {:ok, map()} | {:error, map()}
  def attach(%{binding: {Receiver, {_, route}}} = o) do
    token = make_ref()

    with :ok <- Producer.bind(o, route, token) do
      {:ok, %{o | binding: {Receiver, {o.producer, token, route}}}}
    end
  end

  def attach(o), do: {:ok, o}

  @doc false
  @spec endpoint(term()) :: {:ok, 1..65_535} | {:error, Wotex.Streams.error()}
  def endpoint(%{"uri" => uri, "track" => track, "ssrc" => ssrc, "cname" => cname} = route)
      when map_size(route) == 4 and is_binary(uri) and byte_size(uri) <= 128 and
             is_binary(track) and byte_size(track) in 1..64 and is_binary(cname) and
             byte_size(cname) in 1..64 and ssrc in 1..0xFFFF_FFFF do
    with true <- Regex.match?(~r/\A[ -~]+\z/, cname),
         true <- segment?(track),
         "rtsp://127.0.0.1:" <> tail <- uri,
         [port | path] <- :binary.split(tail, "/", [:global]),
         {number, ""} when number in 1..65_535 <- Integer.parse(port),
         true <- port == to_string(number),
         ["" | parts] when parts != [] <- Enum.reverse(path),
         true <- Enum.all?(parts, &segment?/1) do
      {:ok, number}
    else
      _ -> Schema.error("invalid_input")
    end
  end

  def endpoint(_), do: Schema.error("invalid_input")
  defp segment?(s), do: Regex.match?(~r/\A[A-Za-z0-9][A-Za-z0-9._~=-]{0,63}\z/, s)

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
end
