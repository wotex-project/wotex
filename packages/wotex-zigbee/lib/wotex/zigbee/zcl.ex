defmodule Wotex.Zigbee.ZCL do
  @moduledoc """
  Reads the values of attributes, such as a temperature or a battery level.

  `read_attributes/4` makes the question. `decode_attributes/3` reads the answer, and also
  reports that a device sends by itself.

  | In the message | Result |
  | --- | --- |
  | A value | The value with its type |
  | The special "no value" of a type | `:null`, with the original bytes in `:raw` |
  | The device could not read it | A status and no value |
  | A type that this package does not know | The rest of the message as bytes, because its length is unknown |

  For some numbers, such as `0xFFFF`, the message does not show whether it is a value or "no
  value". The attribute's definition decides, so tell `decode_attributes/3` if all numbers are
  valid.

  A message has at most 128 bytes, 32 attributes and 64 bytes for each string. Lists inside
  attributes are not supported. The rules are in ZCL document 07-5123 revision 8.

  This module does not know what an attribute means. Use a device profile for that.
  """

  alias Wotex.Zigbee.Error
  alias Wotex.Zigbee.ZCL.{Value, Wire}

  @max_frame 128
  @max_attributes 32

  @type direction :: :client_to_server | :server_to_client
  @type attribute :: %{
          id: non_neg_integer(),
          status: :success | {:error, byte()},
          type: byte() | nil,
          value: term(),
          raw: binary() | nil
        }
  @type decoded :: %{
          command: :read_response | :report,
          manufacturer: non_neg_integer() | nil,
          direction: direction(),
          sequence: byte(),
          attributes: [attribute()]
        }

  @doc "Encodes at most 32 attribute IDs into a bounded global read request."
  @spec read_attributes([non_neg_integer()], byte(), direction(), non_neg_integer() | nil) ::
          {:ok, binary()} | {:error, Error.t()}
  def read_attributes(ids, sequence, direction, manufacturer \\ nil)

  def read_attributes(ids, sequence, direction, manufacturer)
      when is_list(ids) and length(ids) in 1..@max_attributes and
             is_integer(sequence) and sequence in 0..255 and
             direction in [:client_to_server, :server_to_client] do
    if Enum.all?(ids, &(is_integer(&1) and &1 in 0..0xFFFF)) do
      payload = Enum.reduce(ids, <<>>, fn id, bytes -> <<bytes::binary, id::little-16>> end)
      Wire.encode(0x00, payload, sequence, direction, manufacturer)
    else
      invalid()
    end
  end

  def read_attributes(_, _, _, _), do: invalid()

  @doc """
  Decodes one finite Read Attributes Response or Report Attributes frame.

  Standard non-values become `:null`, with their original wire bytes in
  `:raw`. The optional `full_range_ids` list selects at most 32 distinct
  numeric attribute IDs whose adopted definition uses the full range,
  including the otherwise reserved non-value. Those records retain their
  integer value. Selection for a successful nonnumeric record is refused.
  The caller owns the cluster and manufacturer context that justifies this policy.

  An unsupported type has unknown width in this finite profile. Its `:raw`
  retains the entire remaining payload, and no further record boundaries are
  inferred from that opaque tail.
  """
  @spec decode_attributes(binary(), pos_integer(), [non_neg_integer()]) ::
          {:ok, decoded()} | {:error, Error.t()}
  def decode_attributes(bytes, max_attributes \\ @max_attributes, full_range_ids \\ [])

  def decode_attributes(bytes, max_attributes, full_range_ids)
      when is_binary(bytes) and byte_size(bytes) <= @max_frame and
             is_integer(max_attributes) and max_attributes in 1..@max_attributes and
             is_list(full_range_ids) and length(full_range_ids) <= @max_attributes do
    with true <- full_range_ids?(full_range_ids),
         {:ok, header, payload} <- Wire.parse(bytes),
         true <- header.command in [1, 0x0A],
         header = %{header | command: if(header.command == 1, do: :read_response, else: :report)},
         {:ok, attributes} <-
           parse_attributes(payload, header.command, max_attributes, full_range_ids, []) do
      {:ok, Map.put(header, :attributes, attributes)}
    else
      _ -> invalid()
    end
  end

  def decode_attributes(_, _, _), do: invalid()

  defp full_range_ids?(ids),
    do:
      Enum.all?(ids, &(is_integer(&1) and &1 in 0..0xFFFF)) and
        length(ids) == length(Enum.uniq(ids))

  defp parse_attributes(<<>>, _, _, _, []), do: invalid()
  defp parse_attributes(<<>>, _, _, _, attributes), do: {:ok, Enum.reverse(attributes)}
  defp parse_attributes(_, _, 0, _, _), do: invalid()

  defp parse_attributes(
         <<id::little-16, status, rest::binary>>,
         :read_response,
         remaining,
         full_range_ids,
         attributes
       )
       when status != 0 do
    attribute = %{id: id, status: {:error, status}, type: nil, value: nil, raw: nil}
    parse_attributes(rest, :read_response, remaining - 1, full_range_ids, [attribute | attributes])
  end

  defp parse_attributes(
         <<id::little-16, 0, type, rest::binary>>,
         :read_response,
         remaining,
         full_range_ids,
         attributes
       ) do
    append_value(id, type, rest, :read_response, remaining, full_range_ids, attributes)
  end

  defp parse_attributes(
         <<id::little-16, type, rest::binary>>,
         :report,
         remaining,
         full_range_ids,
         attributes
       ) do
    append_value(id, type, rest, :report, remaining, full_range_ids, attributes)
  end

  defp parse_attributes(_, _, _, _, _), do: invalid()

  defp append_value(id, type, rest, command, remaining, full_range_ids, attributes) do
    with {:ok, value, raw, tail} <- Value.decode(type, rest, id in full_range_ids) do
      attribute = %{id: id, status: :success, type: type, value: value, raw: raw}
      parse_attributes(tail, command, remaining - 1, full_range_ids, [attribute | attributes])
    end
  end

  defp invalid, do: {:error, %Error{kind: :invalid_frame, operation: :zcl}}
end
