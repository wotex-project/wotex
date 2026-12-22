defmodule Wotex.Matter.Bridge.ClockProbe do
  @moduledoc """
  Asks the Matter bridge program for the time on its clock.

  The program and the BEAM have different clocks. To compare them, the connection notes its
  own time, sends a probe, and notes the time again when the answer arrives.
  `Wotex.Matter.Bridge.ClockProjection.new/5` calculates the difference from these three
  times.

  `encode/2` makes a probe from the 16-byte ID of the connection and a number from 1 up. Use a
  higher number each time. `decode/3` accepts only the answer with the same ID and number. A
  message is one line of at most 512 bytes. Errors contain nothing from the message.

  These functions do not read a clock or change a deadline.
  """

  alias Wotex.Matter.Error

  @uint64 0xFFFFFFFFFFFFFFFF
  @keys ~w(v backend type generation id native_ms)
  @limits [
    max_bytes: 511,
    max_depth: 1,
    max_nodes: 16,
    max_collection_size: 6,
    max_string_bytes: 32
  ]

  @doc "Writes the question for the clock of the program."
  @spec encode(term(), term()) :: {:ok, binary()} | {:error, Error.t()}
  def encode(generation, id)
      when is_binary(generation) and byte_size(generation) == 16 and is_integer(id) and
             id in 1..@uint64 do
    frame = %{
      "v" => 1,
      "backend" => "matter-bridge",
      "type" => "clock-probe",
      "generation" => Base.encode16(generation, case: :lower),
      "id" => Integer.to_string(id)
    }

    {:ok, Jason.encode!(frame) <> "\n"}
  end

  def encode(_, _), do: invalid()

  @doc "Decodes only the correlated six-field sample, retaining its native clock domain."
  @spec decode(term(), term(), term()) :: {:ok, non_neg_integer()} | {:error, Error.t()}
  def decode(frame, generation, id)
      when is_binary(frame) and byte_size(frame) in 1..512 and is_binary(generation) and
             byte_size(generation) == 16 and is_integer(id) and id in 1..@uint64 do
    with true <- :binary.last(frame) == 10,
         body = binary_part(frame, 0, byte_size(frame) - 1),
         :nomatch <- :binary.match(body, ["\n", "\r", <<0>>]),
         {:ok, value} <- Wotex.JSON.decode(body, @limits),
         true <- is_map(value) and Enum.sort(Map.keys(value)) == Enum.sort(@keys),
         true <- value["v"] === 1 and value["backend"] === "matter-bridge",
         true <- value["type"] === "clock-sample",
         true <- value["generation"] === Base.encode16(generation, case: :lower),
         true <- value["id"] === Integer.to_string(id),
         {:ok, native_ms} <- uint64(value["native_ms"]) do
      {:ok, native_ms}
    else
      _ -> invalid()
    end
  end

  def decode(_, _, _), do: invalid()

  defp uint64(value) when is_binary(value) and byte_size(value) in 1..20 do
    case Integer.parse(value) do
      {number, ""} when number in 0..@uint64 ->
        if Integer.to_string(number) == value, do: {:ok, number}, else: :error

      _ ->
        :error
    end
  end

  defp uint64(_), do: :error
  defp invalid, do: {:error, Error.new(:invalid_frame)}
end
