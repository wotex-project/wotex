defmodule Wotex.Runtime.Codec.Wire do
  @moduledoc """
  Reads and writes the messages between the Runtime and a decoder program.

  You need this only if you write your own `Wotex.Runtime.Codec.Executor`. A message is one line
  of JSON of at most 131,072 bytes. `feed/2` takes the output of the program and returns the
  complete messages.

  Starting and stopping the program, matching answers to requests and deadlines are up to you.
  Inspecting the state does not show bytes from the program.
  """

  alias Wotex.Runtime.Codec
  alias Wotex.Runtime.Codec.{Grammar, Value}
  alias Wotex.Runtime.Implementation.{Error, JSON}
  alias Wotex.Runtime.Implementation.Grammar, as: ImplementationGrammar

  @safe 9_007_199_254_740_991
  @frame 131_072
  @queue 262_144
  @json %{bytes: @frame - 1, depth: 24, nodes: 4096, entries: 256, string: 87_384}
  @identity ~w(instance_id generation descriptor_sha256 contract_id contract_sha256 decode_ms configuration_sha256)
  @refusals ~w(invalid_input unsupported_format unsupported_value output_limit)
  @derive {Inspect, except: [:buffer]}
  @typedoc "Immutable partial frame and explicitly supplied allocation ceilings."
  @type t :: %__MODULE__{buffer: binary(), frame_bytes: pos_integer(), queue_bytes: pos_integer()}
  defstruct buffer: <<>>, frame_bytes: @frame, queue_bytes: @queue

  @doc "Creates an empty stream under closed frame_bytes and queue_bytes limits."
  @spec new(term()) :: {:ok, t()} | {:error, Error.t()}
  def new(limits) do
    if ImplementationGrammar.closed?(limits, [:frame_bytes, :queue_bytes]) and
         is_integer(limits.frame_bytes) and limits.frame_bytes in 1..@frame and
         is_integer(limits.queue_bytes) and limits.queue_bytes in 1..@queue do
      {:ok, %__MODULE__{frame_bytes: limits.frame_bytes, queue_bytes: limits.queue_bytes}}
    else
      {:error, Error.new(:invalid_configuration, :admission, %{})}
    end
  end

  @doc "Admits a chunk before concatenating and returns complete validated frames in order."
  @spec feed(term(), term()) :: {:ok, [map()], t()} | {:error, Error.t()}
  def feed(wire, chunk), do: receive_chunk(wire, chunk, :batch)

  @doc """
  Accepts fragments of a single expected frame.

  Returns the same shape as `feed/2`, with zero or one frame. Any bytes
  after the first LF fail before parsing a second frame. The binding
  still checks direction, correlation and the current exchange state.
  """
  @spec feed_one(term(), term()) :: {:ok, [map()], t()} | {:error, Error.t()}
  def feed_one(wire, chunk), do: receive_chunk(wire, chunk, :single)

  defp receive_chunk(%__MODULE__{} = wire, chunk, mode) when is_binary(chunk) do
    with true <- valid?(wire),
         limit = min(wire.frame_bytes, wire.queue_bytes),
         size = byte_size(wire.buffer) + byte_size(chunk),
         true <- size <= wire.queue_bytes and (mode == :batch or size <= limit),
         {:ok, frames, buffer} <- split(wire.buffer <> chunk, limit, mode, []) do
      {:ok, frames, %{wire | buffer: buffer}}
    else
      _ -> failure()
    end
  end

  defp receive_chunk(_, _, _), do: failure()

  @doc "Validates one complete LF-terminated frame, including duplicate-key rejection."
  @spec decode(term()) :: {:ok, map()} | {:error, Error.t()}
  def decode(bytes) when is_binary(bytes) and byte_size(bytes) in 2..@frame do
    size = byte_size(bytes) - 1

    with <<body::binary-size(^size), 10>> <- bytes,
         :nomatch <- :binary.match(body, ["\r", "\n"]),
         {:ok, frame} <- JSON.decode(body, @json),
         true <- frame?(frame) do
      {:ok, frame}
    else
      _ -> failure()
    end
  end

  def decode(_), do: failure()

  @doc "Validates a frame map and emits its JCS bytes followed by LF."
  @spec encode(term()) :: {:ok, binary()} | {:error, Error.t()}
  def encode(frame), do: encode(frame, @frame)

  @doc "Encodes a frame under the supplied byte ceiling including its final LF."
  @spec encode(term(), term()) :: {:ok, binary()} | {:error, Error.t()}
  def encode(frame, frame_bytes) when is_integer(frame_bytes) and frame_bytes in 1..@frame do
    with {:ok, body} <- encoded(frame, frame_bytes) do
      {:ok, body <> "\n"}
    end
  end

  def encode(_, _), do: failure()

  @doc """
  Encodes a process-codec request under the Call's effective limits.

  Checks the canonical envelope and expansion size before Base64 encoding
  raw input. The consumer supplies the next sequence and remaining positive
  budget in milliseconds. This pure function neither advances the sequence
  nor checks a clock or the current admission.
  """
  @spec encode_request(term(), term(), term(), term(), term()) ::
          {:ok, binary()} | {:error, Error.t()}
  def encode_request(input, metadata, call, sequence, budget_ms) do
    with :ok <- Codec.validate_request(input, metadata, call),
         admission = call.plan.admission,
         :ok <- process_binding(admission),
         limits = admission.value["limits"],
         true <- positive?(sequence, @safe),
         true <- positive?(budget_ms, min(1000, limits["request_ms"])) do
      envelope = %{
        "v" => 1,
        "type" => "decode",
        "seq" => sequence,
        "request_id" => call.context.request_id,
        "budget_ms" => budget_ms,
        "bytes" => %{"type" => "bytes", "base64" => ""},
        "metadata" => metadata
      }

      expand(envelope, input, min(@frame, limits["frame_bytes"]))
    else
      {:error, %Error{}} = error -> error
      _ -> invalid_request()
    end
  end

  defp process_binding(admission) do
    if admission.descriptor.value["binding"]["id"] == "process-codec",
      do: :ok,
      else: {:error, Error.new(:incompatible_binding, :admission, %{})}
  end

  # Base64 contains no JSON escape characters. Reserve exactly its padded
  # length and the final LF before encoding the remaining fields.
  defp expand(envelope, input, limit) do
    room = limit - 1 - 4 * div(byte_size(input) + 2, 3)

    with true <- room > 0,
         {:ok, _} <- JSON.encode(envelope, %{@json | bytes: room}),
         frame = put_in(envelope, ["bytes", "base64"], Base.encode64(input)),
         {:ok, body} <- JSON.encode(frame, %{@json | bytes: limit - 1}) do
      {:ok, body <> "\n"}
    else
      _ -> invalid_request()
    end
  end

  defp invalid_request, do: {:error, Error.new(:invalid_input, :admission, %{})}

  @doc "Validates the closed v1 frame grammar without implying exchange state."
  @spec validate(term()) :: {:ok, map()} | {:error, Error.t()}
  def validate(frame) do
    with {:ok, _} <- encoded(frame, @frame), do: {:ok, frame}
  end

  defp encoded(frame, limit) do
    with true <- frame?(frame),
         {:ok, body} <- JSON.encode(frame, %{@json | bytes: limit - 1}) do
      {:ok, body}
    else
      _ -> failure()
    end
  end

  defp valid?(wire) do
    ImplementationGrammar.closed?(Map.from_struct(wire), [:buffer, :frame_bytes, :queue_bytes]) and
      is_binary(wire.buffer) and byte_size(wire.buffer) < wire.frame_bytes and
      byte_size(wire.buffer) < wire.queue_bytes and :binary.match(wire.buffer, "\n") == :nomatch and
      match?({:ok, _}, new(Map.take(wire, [:frame_bytes, :queue_bytes])))
  end

  defp split(bytes, limit, mode, frames) do
    case :binary.match(bytes, "\n") do
      {index, 1} when index + 1 <= limit and (mode == :batch or index + 1 == byte_size(bytes)) ->
        <<line::binary-size(^index + 1), rest::binary>> = bytes

        with {:ok, frame} <- decode(line) do
          split(rest, limit, mode, [frame | frames])
        end

      :nomatch when byte_size(bytes) < limit ->
        # A sub-binary can otherwise keep the entire consumed batch alive.
        tail =
          if :binary.referenced_byte_size(bytes) > byte_size(bytes),
            do: :binary.copy(bytes),
            else: bytes

        {:ok, Enum.reverse(frames), tail}

      _ ->
        failure()
    end
  end

  defp frame?(%{"v" => 1, "type" => "hello"} = frame), do: hello?(frame)

  defp frame?(%{"v" => 1, "type" => "ready"} = frame),
    do: closed?(frame, @identity) and identity?(frame)

  defp frame?(%{"v" => 1, "type" => "decode"} = frame), do: decode_frame?(frame)

  defp frame?(%{"v" => 1, "type" => "result"} = frame),
    do:
      closed?(frame, ~w(seq request_id value)) and correlation?(frame) and
        match?({:ok, _}, Value.validate(frame["value"]))

  defp frame?(%{"v" => 1, "type" => "refusal"} = frame),
    do:
      closed?(frame, ~w(seq request_id code)) and correlation?(frame) and
        frame["code"] in @refusals

  defp frame?(%{"v" => 1, "type" => "stop"} = frame), do: closed?(frame, [])

  defp frame?(_), do: false
  defp closed?(frame, keys), do: ImplementationGrammar.closed?(frame, ["v", "type" | keys])

  defp hello?(frame) do
    closed?(frame, ["configuration" | @identity]) and identity?(frame) and
      Grammar.flat?(frame["configuration"]) and
      JSON.digest(frame["configuration"]) == {:ok, frame["configuration_sha256"]}
  end

  defp identity?(frame) do
    ImplementationGrammar.token?(frame["instance_id"]) and positive?(frame["generation"], @safe) and
      ImplementationGrammar.digest?(frame["descriptor_sha256"]) and
      ImplementationGrammar.token?(frame["contract_id"]) and
      ImplementationGrammar.digest?(frame["contract_sha256"]) and
      positive?(frame["decode_ms"], 1000) and
      ImplementationGrammar.digest?(frame["configuration_sha256"])
  end

  defp decode_frame?(frame) do
    closed?(frame, ~w(seq request_id budget_ms bytes metadata)) and correlation?(frame) and
      positive?(frame["budget_ms"], 1000) and input?(frame["bytes"]) and
      Grammar.flat?(frame["metadata"])
  end

  defp correlation?(frame), do: positive?(frame["seq"], @safe) and request_id?(frame["request_id"])

  defp request_id?(value),
    do: is_binary(value) and byte_size(value) in 1..256 and String.valid?(value)

  defp positive?(value, max), do: is_integer(value) and value in 1..max

  defp input?(%{"type" => "bytes", "base64" => value} = input)
       when is_binary(value) and byte_size(value) <= 87_384 do
    with true <- ImplementationGrammar.closed?(input, ~w(type base64)),
         true <- decoded_size?(value),
         {:ok, decoded} <- Base.decode64(value),
         true <- byte_size(decoded) <= 65_536 and Base.encode64(decoded) == value do
      true
    else
      _ -> false
    end
  end

  defp input?(_), do: false
  # Check expansion before allocating decoded bytes, including the two possible
  # padding bytes at the maximum encoded input length.
  defp decoded_size?(value) do
    padding =
      cond do
        String.ends_with?(value, "==") -> 2
        String.ends_with?(value, "=") -> 1
        true -> 0
      end

    rem(byte_size(value), 4) == 0 and div(byte_size(value) * 3, 4) - padding <= 65_536
  end

  defp failure, do: {:error, Error.new(:protocol_fault, :decode, %{})}
end
