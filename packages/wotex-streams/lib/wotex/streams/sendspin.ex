defmodule Wotex.Streams.Sendspin do
  @moduledoc """
  Receives music from a Sendspin server as a player.

  It supports the core v1 and player v1 messages of aiosendspin 10.0.2. You make the connection and pair the
  player; this package reads the audio messages.

  1. `install/5` makes the options for a session. Add them to `Wotex.Streams.Session.child_spec/1`.
  2. Give the session the only access to the connection.
  3. Open and start the session, and give each message to `ingest/5`.

  Starting the session means that you receive audio. Playing it, keeping the clocks equal and choosing a group
  are up to you. Do not put passwords in the session.

  If the pairing, connection, group, source, stream or clock changes, approve it again and start a new
  session.
  """

  alias Wotex.Streams.{Budget, Descriptor, Registration, Schema, Session}
  alias Wotex.Streams.Sendspin.{Packet, Receiver}

  @schema Path.expand("../../../priv/schemas/sendspin.json", __DIR__)
  @vector Path.expand("../../../priv/vectors/sendspin.json", __DIR__)
  @external_resource @schema
  @external_resource @vector
  @sources ~w(sendspin/packet.ex sendspin/receiver.ex)
  for source <- @sources do
    @external_resource Path.join(__DIR__, source)
  end

  @bytes File.read!(@schema)
  @rules JSON.decode!(@bytes)
  @implementation [
    File.read!(__ENV__.file) | Enum.map(@sources, &File.read!(Path.join(__DIR__, &1)))
  ]
  ref = fn suffix, bytes ->
    %{
      "id" => @rules["id"] <> suffix,
      "version" => @rules["version"],
      "sha256" => :crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)
    }
  end

  @contracts ~w(parameter_schema security_contract timing_contract resource_contract lifecycle_contract)
  @registration Map.take(@rules, ~w(directions operations roles))
                |> Map.merge(Map.new(@contracts, &{&1, ref.(":" <> &1, @bytes)}))
                |> Map.merge(%{
                  "profile" => ref.("", @bytes),
                  "implementation_ref" => ref.(":implementation", @implementation),
                  "vector_ref" => ref.(":vectors", File.read!(@vector)),
                  "format_contracts" => [ref.(":pcm", @bytes)]
                })
  @id @rules["id"]
  @maximum @rules["resource_contract"]["max_payload_bytes"]
  @rate @rules["timing_contract"]["rate_n"]
  @approval @rules["parameter_schema"]["approval"]
  @references @rules["parameter_schema"]["association"]
  @observation @rules["security_contract"]["observation"]
  @epochs ~w(basis session_epoch stream_epoch clock_epoch)

  @typedoc "A contract id, semantic version and SHA-256 digest."
  @type reference_map :: %{required(<<_::16, _::_*8>>) => <<_::40, _::_*8>>}
  @typedoc "Closed contract references and supported profile selections."
  @type registration :: %{
          required(<<_::40, _::_*8>>) =>
            reference_map() | nonempty_list(<<_::32, _::_*8>> | reference_map())
        }
  @typedoc """
  Your functions for the state of the other side, the clock of the player, and freeing a buffer.
  """
  @type ports :: %{
          observe: (pid(), String.t() -> {:ok, map(), integer()} | :error),
          project: (pid(), String.t(), non_neg_integer() ->
                      {:ok, String.t(), non_neg_integer(), integer()} | :error),
          release: (String.t(), Wotex.Streams.Binding.context() -> :ok | :error)
        }

  @doc "Returns the registration, to compare it with the one that you saved."
  @spec registration() :: registration()
  def registration, do: @registration

  @doc """
  Checks a private approval and all port shapes without invoking any callback.

  See `priv/vectors/sendspin.json` for example values. Bind the descriptor,
  basis and epochs to the current session. Bind each private reference to
  one independently verified identity or generation. Never reuse an earlier
  generation after a change, even if the group returns to its former state.

  Return `{:ok, observation, until_us}` from `observe.(session, operation)`
  using both peers' current state and a signed expiry on the session clock.
  Refuse missing evidence. Return `{:ok, clock_ref, timestamp_us, play_time_us}`
  from `project.(session, clock_ref, timestamp_us)` using the current player
  filter and the same local clock. The configured output delay is zero.

  Return `:ok` from `release.(connection_ref, context)` only after local
  detachment. Monitor the session and retain custody on uncertain release.
  Continue servicing native stream, availability and membership changes.
  """
  @spec install(term(), term(), term(), term(), term()) ::
          {:ok, map()} | {:error, Wotex.Streams.error()}
  def install(pin, descriptor, limits, approval, ports) do
    with :ok <- Registration.check(pin, @registration, descriptor, "open", limits),
         {:ok, epoch} <- track(descriptor),
         :ok <- private(approval, ports, limits),
         true <- approval["descriptor"] === descriptor,
         true <- approval["association"]["server_clock_epoch"] == epoch do
      binding = {Receiver, {@registration, Budget.detach(approval), ports}}

      profile = %{
        descriptor: descriptor,
        operations: @registration["operations"] -- ["renew"],
        flags: []
      }

      {:ok, %{profile: profile, binding: binding}}
    else
      false -> Schema.error("stale_basis")
      error -> error
    end
  end

  @doc """
  Offers one complete authenticated player body through the configured producer.

  Supply a type-4 header followed by 1,200 stereo sample pairs in signed
  16-bit little-endian PCM at 48 kHz. Use the private connection reference,
  current stream epoch and local callback receipt. The receiver gets the
  4,800 payload bytes and releases normal session credit. On acceptance the
  producer receives decimal microseconds for the server timestamp, local
  projection and send-ahead measurement. Saturated measurements are null.
  These values neither schedule output nor prove that playback took place.
  """
  @spec ingest(term(), term(), term(), term(), term()) :: Session.reply()
  def ingest(session, packet, connection_ref, stream_epoch, receipt) do
    Session.ingest(session, {:sendspin, packet, connection_ref, stream_epoch, receipt})
  end

  @doc false
  @spec check(map()) :: :ok | {:error, Wotex.Streams.error()}
  def check(%{binding: {Receiver, {pin, approval, ports}}} = options) do
    with {:ok, config} <- install(pin, options.descriptor, options.limits, approval, ports),
         true <- options.profile === config.profile do
      current(options, approval)
    else
      false -> Schema.error("unsupported_profile")
      error -> error
    end
  end

  def check(%{binding: {Receiver, _}}), do: Schema.error("unsupported_profile")
  def check(%{descriptor: %{"profile" => %{"id" => @id}}}), do: Schema.error("unsupported_profile")
  def check(_), do: :ok

  @doc false
  @spec attach(map(), pid()) :: map()
  def attach(%{binding: {Receiver, {_, approval, ports}}} = options, session) do
    approved = Budget.detach(approval)
    expected = observation(approved["association"])
    guard = Receiver.guard(session, options.guard, options.basis, ports.observe, expected)
    %{options | binding: {Receiver, {@registration, approved, ports}}, guard: guard}
  end

  def attach(options, _), do: options

  defp track(%{
         "tracks" => [
           %{
             "clock" => %{"rate_n" => @rate, "rate_d" => 1, "epoch" => epoch},
             "maximum_frame_bytes" => @maximum
           }
         ],
         "requires" => []
       }),
       do: {:ok, epoch}

  defp track(_), do: Schema.error("unsupported_format")

  defp private(approval, %{observe: observe, project: project, release: release} = ports, limits)
       when map_size(ports) == 3 and is_function(observe, 2) and is_function(project, 3) and
              is_function(release, 2) do
    with true <- Budget.fits?(approval, limits),
         true <- fields?(approval, @approval),
         {:ok, _} <- Descriptor.new(approval["descriptor"], limits),
         true <- Enum.all?(@epochs, &Packet.id?(approval[&1])),
         true <- references?(approval["association"]),
         true <- Budget.fits?(observation(approval["association"]), limits) do
      :ok
    else
      _ -> Schema.error("invalid_input")
    end
  end

  defp private(_, _, _), do: Schema.error("invalid_input")

  defp fields?(map, keys),
    do: is_map(map) and map_size(map) == length(keys) and Enum.all?(keys, &Map.has_key?(map, &1))

  defp references?(refs) do
    fields?(refs, @references) and Enum.all?(@references, &Packet.id?(refs[&1])) and
      length(Enum.uniq(Map.values(refs))) == length(@references)
  end

  defp current(o, a) do
    status = o.initial_status

    if a["basis"] == o.basis and a["clock_epoch"] == o.clock_epoch and
         a["session_epoch"] == status["session_epoch"] and
         a["stream_epoch"] == hd(status["streams"])["stream_epoch"],
       do: :ok,
       else: Schema.error("stale_basis")
  end

  defp observation(association) do
    @observation
    |> Map.put("association", association)
    |> put_in(["group", "members"], [association["player_ref"]])
  end
end
