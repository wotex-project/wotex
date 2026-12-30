defmodule Wotex.Streams.SecureCamera do
  @moduledoc """
  Short, authenticated H.264 packet reception over an interleaved TLS connection.

  Pin `registration/0` and grant the exact `basis/2` of the descriptor and
  private route. Install the binding before supervising a dormant producer
  with `child_spec/1` and its `Wotex.Streams.Session`. Only an authorized
  open connects. Release each delivered packet. Stop sends one TEARDOWN
  and close retires locally. A new session needs a new producer and epochs.

  Each payload is an opaque single unit, aggregate or fragment. No
  decoding, playback, trusted clock or separate SRTP layer is implied.
  """

  alias Wotex.Streams.{LiveCamera, Schema}
  alias Wotex.Streams.LiveCamera.{Profile, Receiver}
  alias Wotex.Streams.SecureCamera.Route

  @schema Path.expand("../../../priv/schemas/secure-camera.json", __DIR__)
  @vector Path.expand("../../../priv/vectors/secure-camera.json", __DIR__)
  @external_resource @schema
  @external_resource @vector
  @sources ~w(live_camera/profile.ex secure_camera/route.ex secure_camera/tls.ex secure_camera/wire.ex
              secure_camera/presentation.ex secure_camera/media.ex live_camera.ex
              live_camera/producer.ex live_camera/socket.ex live_camera/wire.ex
              live_camera/receiver.ex)
  for source <- @sources do
    @external_resource Path.join(__DIR__, source)
  end

  @implementation [
    File.read!(__ENV__.file) | Enum.map(@sources, &File.read!(Path.join(__DIR__, &1)))
  ]
  @contract Profile.build(File.read!(@schema), File.read!(@vector), @implementation)
  @registration @contract.registration
  @id @registration["profile"]["id"]

  @doc "Returns the exact profile, implementation, vector and format pins."
  @spec registration() :: Wotex.Streams.RTP.registration()
  def registration, do: @registration

  @doc "Returns the exact guard reference for this descriptor and private input, including its callback."
  @spec basis(map(), map()) :: binary()
  defdelegate basis(descriptor, route), to: LiveCamera

  @doc "Returns the dormant, temporary camera producer for a local owner and descriptor id."
  @spec child_spec(term()) :: Supervisor.child_spec()
  defdelegate child_spec(options), to: LiveCamera

  @doc """
  Admits a pinned receive binding without opening a socket or calling the credential resolver.

  Supply exactly `"uri"` (rtsps, literal IPv4, port, path without a final
  slash), `"track"` (one control segment), `"ca_der"`, `"certificate_sha256"`
  (lowercase leaf pin), `"offer"` and `"credentials"` (a zero-arity function
  returning `{:ok, username, password}` for each authorized handoff).

  Use `"avp"` for the AVP description. Select `"tls-interleaved"` only for
  an approved server that advertises a secure media alternative and
  explicitly accepts interleaved RTP inside TLS. Both use a single
  verified TLS 1.3 connection. Neither satisfies an SRTP requirement.
  """
  @spec install(term(), term(), term(), term()) :: {:ok, map()} | {:error, Wotex.Streams.error()}
  def install(pin, descriptor, limits, route) do
    with {:ok, profile} <- Profile.admit(@contract, pin, descriptor, limits),
         {:ok, route} <- Route.new(route) do
      {:ok, %{binding: {Receiver, {:secure, pin, route}}, profile: profile}}
    end
  end

  @doc false
  @spec check(map()) :: :ok | {:error, map()}
  def check(%{binding: {Receiver, {:secure, pin, %Route{input: input}}}} = o) do
    Profile.check(o, input, install(pin, o.descriptor, o.limits, input))
  end

  def check(%{binding: {Receiver, _}}), do: Schema.error("unsupported_profile")
  def check(%{descriptor: %{"profile" => %{"id" => @id}}}), do: Schema.error("unsupported_profile")
  def check(_), do: :ok
end
