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
      state = %{state | buffer: state.buffer <> chunk}

      case split_line(state) do
        :incomplete when byte_size(state.buffer) > state.max_line_bytes -> line_too_long()
        split -> lines(split, state, [])
      end
    end

    defp lines({:line, line, rest}, state, events),
      do: consume(%{state | buffer: rest, searched: 0}, line, events)

    defp lines({:wait, position}, state, events),
      do: {:ok, Enum.reverse(events), %{state | searched: position}}

    defp lines(:incomplete, state, events),
      do: {:ok, Enum.reverse(events), %{state | searched: byte_size(state.buffer)}}

    defp consume(state, line, _) when byte_size(line) > state.max_line_bytes, do: line_too_long()

    defp consume(state, line, events) do
      case handle_line(state, line) do
        {:ok, nil, next} -> lines(split_line(next), next, events)
        {:ok, event, next} -> lines(split_line(next), next, [event | events])
        {:error, error} -> {:error, error}
      end
    end

    defp line_too_long do
      {:error,
       Error.new(:sse_line_too_long, :transport, "SSE line exceeds the byte bound",
         class: :protocol
       )}
    end

    defp split_line(%{buffer: buffer, searched: searched}) do
      scope = {searched, byte_size(buffer) - searched}

      case :binary.match(buffer, ["\n", "\r"], scope: scope) do
        {position, 1} -> split_at(buffer, position)
        :nomatch -> :incomplete
      end
    end

    # A CR at the end may be the first half of CRLF; wait for more bytes.
    defp split_at(buffer, position) do
      line = binary_part(buffer, 0, position)
      rest = byte_size(buffer) - position

      case binary_part(buffer, position, min(rest, 2)) do
        "\r" -> {:wait, position}
        "\r\n" -> {:line, line, binary_part(buffer, position + 2, rest - 2)}
        _ -> {:line, line, binary_part(buffer, position + 1, rest - 1)}
      end
    end

    defp handle_line(state, ""), do: dispatch(state)
    defp handle_line(state, ":" <> _), do: {:ok, nil, state}

    defp handle_line(state, line) do
      {field, value} =
        case :binary.match(line, ":") do
          {position, 1} ->
            value = binary_part(line, position + 1, byte_size(line) - position - 1)
            {binary_part(line, 0, position), String.replace_prefix(value, " ", "")}

          :nomatch ->
            {line, ""}
        end

      field(state, field, value)
    end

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
