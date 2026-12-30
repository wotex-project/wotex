# Compiled only when the optional package behind this seam is present;
# the base package stays usable without it.
if Code.ensure_loaded?(Wotex.Binding.HTTP.Client) do
  defmodule Wotex.Lab.Adapters.HTTP.SSE.Parser do
    @moduledoc """
    Reads Server-Sent Events from pieces of a stream.

    Give it the bytes as they arrive; they may be cut anywhere, even in the middle of a character. It knows all line endings,
    comments and events with more than one `data` line. `id` is ignored if it contains a NUL, and `retry` if it is not a
    number.

    A line over `max_line_bytes` or an event over `max_event_bytes` is an error.
    """

    alias Wotex.Binding.HTTP.SSE.Event
    alias Wotex.Lab.Error

    @type t :: %__MODULE__{
            buffer: binary(),
            searched: non_neg_integer(),
            data: [binary()],
            data_bytes: non_neg_integer(),
            event: String.t() | nil,
            id: String.t() | nil,
            retry: non_neg_integer() | nil,
            max_line_bytes: pos_integer(),
            max_event_bytes: pos_integer()
          }

    # `searched` is how much of the unfinished line has no line ending, and `data_bytes` the size
    # of the event so far. Without them, many small pieces would be read again and again.
    defstruct buffer: "",
              searched: 0,
              data: [],
              data_bytes: 0,
              event: nil,
              id: nil,
              retry: nil,
              max_line_bytes: 65_536,
              max_event_bytes: 262_144

    @doc "Makes a parser with limits for one line and one event."
    @spec new(keyword()) :: t()
    def new(opts \\ []) do
      %__MODULE__{
        max_line_bytes: Keyword.get(opts, :max_line_bytes, 65_536),
        max_event_bytes: Keyword.get(opts, :max_event_bytes, 262_144)
      }
    end

    @doc "Consumes a chunk and returns dispatched events with the updated state."
    @spec feed(t(), binary()) :: {:ok, [Event.t()], t()} | {:error, Error.t()}
    def feed(%__MODULE__{} = state, chunk) when is_binary(chunk) do
      # Only a final CR can be pending. Otherwise search the incoming
      # bytes before appending, so an unfinished line stays appendable.
      position =
        if state.searched < byte_size(state.buffer),
          do: state.searched,
          else: find_end(chunk, state.searched)

      lines(state, state.buffer <> chunk, position, [])
    end

    defp lines(state, _, position, _) when position > state.max_line_bytes, do: line_too_long()

    defp lines(state, buffer, position, events) when position == byte_size(buffer),
      do: finish(state, buffer, position, events)

    defp lines(state, buffer, position, events) do
      <<line::binary-size(^position), sep, rest::binary>> = buffer

      case {sep, rest} do
        {?\r, ""} -> finish(state, buffer, position, events)
        {?\r, "\n" <> tail} -> consume(state, line, tail, events)
        _ -> consume(state, line, rest, events)
      end
    end

    defp finish(state, buffer, searched, events),
      do: {:ok, Enum.reverse(events), %{state | buffer: buffer, searched: searched}}

    defp consume(state, line, rest, events) do
      case handle_line(state, line) do
        {:ok, nil, next} -> lines(next, rest, find_end(rest, 0), events)
        {:ok, event, next} -> lines(next, rest, find_end(rest, 0), [event | events])
        {:error, error} -> {:error, error}
      end
    end

    defp line_too_long do
      {:error,
       Error.new(:sse_line_too_long, :transport, "SSE line exceeds the byte bound",
         class: :protocol
       )}
    end

    # Skip bytes already checked on earlier feeds. A direct scan also
    # avoids building a multi-pattern matcher for each short field.
    defguardp content(byte) when byte not in [?\n, ?\r]

    defp find_end(<<a, b, c, d, rest::binary>>, n)
         when content(a) and content(b) and content(c) and content(d),
         do: find_end(rest, n + 4)

    defp find_end(<<>>, n), do: n
    defp find_end(<<byte, _::binary>>, n) when byte in [?\n, ?\r], do: n
    defp find_end(<<_, rest::binary>>, n), do: find_end(rest, n + 1)

    defp handle_line(state, ""), do: dispatch(state)
    defp handle_line(state, ":" <> _), do: {:ok, nil, state}

    defp handle_line(state, "data:" <> value), do: field(state, "data", trim_space(value))

    defp handle_line(state, line) do
      case :binary.split(line, ":") do
        [name, value] -> field(state, name, trim_space(value))
        [name] -> field(state, name, "")
      end
    end

    defp trim_space(" " <> value), do: value
    defp trim_space(value), do: value

    defp field(state, "data", value) do
      total = state.data_bytes + byte_size(value)

      if total > state.max_event_bytes do
        {:error,
         Error.new(:sse_event_too_large, :transport, "SSE event data exceeds the byte bound",
           class: :protocol
         )}
      else
        # One more byte for the line feed that will join it to the next value.
        {:ok, nil, %{state | data: [value | state.data], data_bytes: total + 1}}
      end
    end

    defp field(state, "event", value), do: {:ok, nil, %{state | event: value}}

    defp field(state, "id", value) do
      if String.contains?(value, <<0>>),
        do: {:ok, nil, state},
        else: {:ok, nil, %{state | id: value}}
    end

    defp field(state, "retry", value) do
      case Integer.parse(value) do
        {retry, ""} when retry >= 0 -> {:ok, nil, %{state | retry: retry}}
        _ -> {:ok, nil, state}
      end
    end

    defp field(state, _, _), do: {:ok, nil, state}

    defp dispatch(%{data: []} = state), do: {:ok, nil, reset(state)}

    defp dispatch(state) do
      data =
        state.data
        |> Enum.reverse()
        |> Enum.join("\n")

      if String.valid?(data) do
        case Event.new(data, event: blank_to_nil(state.event), id: state.id, retry: state.retry) do
          {:ok, event} ->
            {:ok, event, reset(state)}

          {:error, _} ->
            {:error,
             Error.new(:sse_event_invalid, :transport, "SSE event is invalid", class: :protocol)}
        end
      else
        {:error,
         Error.new(:sse_event_invalid, :transport, "SSE event data is not valid UTF-8",
           class: :protocol
         )}
      end
    end

    defp reset(state), do: %{state | data: [], data_bytes: 0, event: nil, retry: nil}

    defp blank_to_nil(""), do: nil
    defp blank_to_nil(value), do: value
  end
end
