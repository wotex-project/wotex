defmodule Wotex.Streams.WebRTC do
  @moduledoc """
  Receives messages from a WebRTC data channel.

  You make the WebRTC connection; this module checks and passes on its messages. It was made for one
  situation: Firefox ESR 153.9.0 that answers and aiortc 1.14.0 that offers, connected directly over UDP. Channel
  1 has the label `wotex` and the protocol `wotex.binary.v1`, and is reliable and ordered.

  1. `install/5` makes the options for a session. Add them to `Wotex.Streams.Session.child_spec/1`.
  2. Give the session the only access to the channel.
  3. Open and start the session, and give each binary message to `Wotex.Streams.Session.ingest/2` as one frame.
     Number the frames and add the time of receipt; both must go up. Do not add source ticks or flags.

  Refuse text messages and messages over 1,024 bytes before that. For a new connection, start a new session.
  Checking who is on the other side is up to you.
  """

  alias Wotex.Streams.{Budget, Registration, Schema}
  alias Wotex.Streams.WebRTC.Receiver

  @schema Path.expand("../../../priv/schemas/webrtc.json", __DIR__)
  @vector Path.expand("../../../priv/vectors/webrtc.json", __DIR__)
  @external_resource @schema
  @external_resource @vector
  @sources ~w(webrtc/receiver.ex)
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
                  "format_contracts" => [ref.(":binary", @bytes)]
                })
  @id @rules["id"]
  @maximum @rules["resource_contract"]["max_message_bytes"]
  @approval @rules["parameter_schema"]["approval"]
  @references @rules["parameter_schema"]["association"]
  @states @rules["security_contract"]["ice_states"]
  @observation @rules["security_contract"]["observation"]
  @identity ~r/\A[0-9a-f]{32}\z/
  @epochs ~w(basis session_epoch stream_epoch clock_epoch)
  @uint_max 18_446_744_073_709_551_615

  @typedoc "A contract id, semantic version and SHA-256 digest."
  @type reference_map :: %{required(<<_::16, _::_*8>>) => <<_::40, _::_*8>>}
  @typedoc "Closed contract references and supported profile selections."
  @type registration :: %{
          required(<<_::40, _::_*8>>) =>
            reference_map() | nonempty_list(<<_::32, _::_*8>> | reference_map())
        }
  @typedoc "Your functions for the state of the connection and for freeing a buffer."
  @type ports :: %{
          observe: (pid(), String.t() -> {:ok, map(), integer()} | :error),
          release: (String.t(), Wotex.Streams.Binding.context() -> :ok | :error)
        }

  @doc "Returns the registration for comparison with an independent pin."
  @spec registration() :: registration()
  def registration, do: @registration

  @doc """
  Checks a private approval and callback shapes without invoking either port.

  See `priv/vectors/webrtc.json` for example approval and observation maps.
  The basis and epochs must match the session. Bind the six association
  references to the actual connection, authenticated descriptions, peer,
  local and remote addresses and selected ICE pair. Keep these options
  private. Never derive approval from the observed input.

  `observe.(session_pid, operation)` returns `{:ok, observation, until_us}`
  on the same monotonic clock as the consumer guard. Independently observe
  the transport, certificate fingerprint, nominated pair and open channel
  at every check. Refuse missing evidence. On release, return `:ok` from
  `release.(connection_ref, context)` only after detaching this session
  locally. Monitor the session and retain custody on uncertain cleanup.
  """
  @spec install(term(), term(), term(), term(), term()) ::
          {:ok, map()} | {:error, Wotex.Streams.error()}
  def install(pin, descriptor, limits, approval, ports) do
    with :ok <- Registration.check(pin, @registration, descriptor, "open", limits),
         :ok <- track(descriptor),
         :ok <- private(approval, ports, limits),
         :ok <- approved(descriptor, approval) do
      binding = {Receiver, {@registration, Budget.detach(approval), ports}}
      {:ok, %{profile: profile(descriptor), binding: binding}}
    end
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

  # Capture the session identity before the guard is run in short-lived workers.
  @doc false
  @spec attach(map(), pid()) :: map()
  def attach(%{binding: {Receiver, {_, approval, ports}}} = options, session) do
    approved = Budget.detach(approval)
    expected = observations(approved["association"])
    guard = Receiver.guard(session, options.guard, options.basis, ports.observe, expected)
    %{options | binding: {Receiver, {@registration, approved, ports}}, guard: guard}
  end

  def attach(options, _), do: options

  defp profile(d),
    do: %{descriptor: d, operations: @registration["operations"] -- ["renew"], flags: []}

  defp track(%{
         "tracks" => [%{"clock" => nil, "maximum_frame_bytes" => @maximum}],
         "requires" => []
       }),
       do: :ok

  defp track(_), do: Schema.error("unsupported_format")

  defp private(approval, %{observe: observe, release: release} = ports, limits)
       when map_size(ports) == 2 and is_function(observe, 2) and is_function(release, 2) do
    if Budget.fits?(approval, limits) and valid?(approval) and
         Enum.all?(observations(approval["association"]), &Budget.fits?(&1, limits)),
       do: :ok,
       else: Schema.error("invalid_input")
  end

  defp private(_, _, _), do: Schema.error("invalid_input")

  defp valid?(a) do
    fields?(a, @approval) and fields?(a["association"], @references) and
      Enum.all?(@references, &id?(a["association"][&1])) and
      Enum.all?(["descriptor_id", "stream_id" | @epochs], &id?(a[&1])) and
      revision?(a["revision"]) and is_binary(a["custody_ref"]) and
      byte_size(a["custody_ref"]) in 1..128
  end

  defp fields?(map, keys),
    do: is_map(map) and map_size(map) == length(keys) and Enum.all?(keys, &Map.has_key?(map, &1))

  defp id?(id), do: is_binary(id) and byte_size(id) == 32 and Regex.match?(@identity, id)

  defp revision?(text) when is_binary(text) and byte_size(text) in 1..20 do
    case Integer.parse(text) do
      {n, ""} when n in 0..@uint_max -> Integer.to_string(n) == text
      _ -> false
    end
  end

  defp revision?(_), do: false

  defp approved(d, a) do
    if a["descriptor_id"] == d["id"] and a["revision"] == d["revision"] and
         a["custody_ref"] == d["custody_ref"] and a["stream_id"] == hd(d["tracks"])["id"],
       do: :ok,
       else: Schema.error("stale_basis")
  end

  defp current(o, a) do
    status = o.initial_status

    if a["basis"] == o.basis and a["clock_epoch"] == o.clock_epoch and
         a["session_epoch"] == status["session_epoch"] and
         a["stream_epoch"] == hd(status["streams"])["stream_epoch"],
       do: :ok,
       else: Schema.error("stale_basis")
  end

  defp observations(association) do
    for ice <- @states do
      @observation
      |> put_in(["path", "ice"], ice)
      |> Map.put("association", association)
    end
  end
end
