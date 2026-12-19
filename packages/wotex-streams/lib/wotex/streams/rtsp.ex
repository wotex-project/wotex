defmodule Wotex.Streams.RTSP do
  @moduledoc """
  Reviews complete, previously separated RTSP 1.0 control messages offline.

  Keep the approved URI, service observation and control messages private.
  Supply the approval from a source independent of the capture. The single
  receive track describes control messages, with no media clock. The reader
  never resolves a URI, authenticates the peer or sends a command.

  A successful review establishes consistency of the supplied records.
  It grants no authority to open a connection, play media or repeat a
  command. Delivery, clock trust and remote retirement remain unproved.
  """

  alias Wotex.Streams.{Budget, Registration, Schema}
  alias Wotex.Streams.RTSP.Transcript

  @schema Path.expand("../../../priv/schemas/rtsp.json", __DIR__)
  @vector Path.expand("../../../priv/vectors/rtsp.json", __DIR__)
  @external_resource @schema
  @external_resource @vector
  @sources ~w(rtsp/message.ex rtsp/transcript.ex)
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
                  "format_contracts" => [ref.(":control", @bytes)]
                })
  @max_message @rules["resource_contract"]["max_message_bytes"]
  @max_uri @rules["resource_contract"]["max_uri_bytes"]
  @segment Regex.compile!("\\A" <> @rules["parameter_schema"]["segment"] <> "\\z")

  @typedoc "A reference with id, semantic version and SHA-256."
  @type reference_map :: %{required(<<_::16, _::_*8>>) => <<_::40, _::_*8>>}

  @typedoc "Closed contract references, role, direction and allowed operation."
  @type registration :: %{
          required(<<_::40, _::_*8>>) =>
            reference_map() | nonempty_list(<<_::48, _::_*8>> | reference_map())
        }

  @typedoc "A review of a complete exchange. It contains no private capture fields."
  @type report :: %{required(String.t()) => String.t() | pos_integer() | [String.t()]}

  @doc "Returns the exact installed registration for comparison with a retained pin."
  @spec registration() :: registration()
  def registration, do: @registration

  @doc """
  Compares an approved destination with a Media2 25.12 observation and RTSP transcript.

  The descriptor needs a single clockless control track of 2,048 bytes.
  Approval binds its `id`, `revision` and `custody_ref` plus `clock_epoch`,
  `profile_token`, presentation `uri` and a relative `track` segment.
  The capture has a `media` observation and ordered `exchanges` of SETUP,
  PLAY, optional PAUSE and TEARDOWN. Each exchange includes `request` and
  `response` bytes and two receipts, `sent_at` and `received_at`.
  See `priv/vectors/rtsp.json` for a complete synthetic input.

  Uses only the supplied times. Any refusal discards the entire review.
  """
  @spec review(term(), term(), term(), term(), term()) ::
          {:ok, report()} | {:error, Wotex.Streams.error()}
  def review(pin, descriptor, limits, approval, capture) do
    with :ok <- Registration.check(pin, @registration, descriptor, "status", limits),
         :ok <- track(descriptor),
         :ok <- bounded(approval, limits),
         :ok <- approved(approval, descriptor),
         :ok <- bounded(capture, limits),
         {:ok, exchanges} <- observed(capture, approval) do
      Transcript.review(exchanges, approval, limits)
    end
  end

  defp track(%{
         "tracks" => [%{"clock" => nil, "maximum_frame_bytes" => @max_message}],
         "requires" => []
       }),
       do: :ok

  defp track(_), do: Schema.error("unsupported_format")

  defp bounded(value, limits) do
    if Budget.fits?(value, limits), do: :ok, else: Schema.error("invalid_input")
  end

  defp approved(
         %{
           "id" => id,
           "revision" => revision,
           "custody_ref" => ref,
           "clock_epoch" => epoch,
           "profile_token" => token,
           "track" => track,
           "uri" => uri
         } = approval,
         descriptor
       )
       when map_size(approval) == 7 do
    cond do
      {id, revision, ref} !== {descriptor["id"], descriptor["revision"], descriptor["custody_ref"]} ->
        Schema.error("stale_basis")

      is_binary(epoch) and Regex.match?(~r/\A[0-9a-f]{32}\z/, epoch) and segment?(token) and
        segment?(track) and uri?(uri) ->
        :ok

      true ->
        Schema.error("invalid_input")
    end
  end

  defp approved(_, _), do: Schema.error("invalid_input")

  defp segment?(text),
    do: is_binary(text) and byte_size(text) in 1..64 and Regex.match?(@segment, text)

  defp uri?(text) when is_binary(text) and byte_size(text) <= @max_uri do
    case Regex.run(~r|\Artsp://([0-9.]+):([0-9]{1,5})/(.+)/\z|, text) do
      [_, address, port, path] ->
        ipv4?(String.split(address, ".")) and decimal?(port, 1..65_535) and
          Enum.all?(String.split(path, "/"), &segment?/1)

      _ ->
        false
    end
  end

  defp uri?(_), do: false

  defp ipv4?([_, _, _, _] = parts), do: Enum.all?(parts, &decimal?(&1, 0..255))
  defp ipv4?(_), do: false

  defp decimal?(text, range) when byte_size(text) in 1..5 do
    case Integer.parse(text) do
      {n, ""} -> n in range and Integer.to_string(n) == text
      _ -> false
    end
  end

  defp decimal?(_, _), do: false

  defp observed(%{"media" => media, "exchanges" => pairs} = capture, approval)
       when map_size(capture) == 2 do
    with :ok <- media(media, approval), do: {:ok, pairs}
  end

  defp observed(_, _), do: Schema.error("invalid_input")

  defp media(nil, _), do: Schema.error("unsupported_profile")

  defp media(
         %{
           "service" => service,
           "protocol" => protocol,
           "profile_token" => token,
           "uri" => uri
         } = media,
         approval
       )
       when map_size(media) == 4 do
    cond do
      service != "onvif.media2@25.12" or protocol != "RTSP" -> Schema.error("unsupported_profile")
      token !== approval["profile_token"] or uri !== approval["uri"] -> Schema.error("stale_basis")
      true -> :ok
    end
  end

  defp media(_, _), do: Schema.error("invalid_input")
end
