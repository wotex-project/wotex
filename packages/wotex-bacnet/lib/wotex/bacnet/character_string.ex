defmodule Wotex.BACnet.CharacterString do
  @moduledoc """
  A text from a device, with its character set.

  Not all devices use UTF-8. This keeps the original bytes and the number of the character set, so that nothing is
  lost. Set 0 is UTF-8 and is checked. For another set, convert the bytes yourself. The maximum is 65,536 bytes.

  ## Examples

      iex> {:ok, text} = Wotex.BACnet.CharacterString.new(5, <<233>>)
      iex> {text.character_set, text.bytes}
      {5, <<233>>}
      iex> {:error, error} = Wotex.BACnet.CharacterString.new(0, <<255>>)
      iex> error.code
      :invalid_character_string
  """

  alias Wotex.BACnet.Error
  @enforce_keys [:character_set, :bytes]
  defstruct [:character_set, :bytes]
  @type t :: %__MODULE__{character_set: 0..255, bytes: binary()}

  @doc "Retains encoded text identity; character set zero requires valid UTF-8."
  @spec new(term(), term()) :: {:ok, t()} | {:error, Error.t()}
  def new(character_set, bytes)
      when is_integer(character_set) and character_set in 0..255 and is_binary(bytes) and
             byte_size(bytes) <= 65_536 do
    if character_set != 0 or String.valid?(bytes),
      do: {:ok, %__MODULE__{character_set: character_set, bytes: bytes}},
      else: {:error, Error.new(:invalid_character_string)}
  end

  def new(_, _), do: {:error, Error.new(:invalid_character_string)}
end
