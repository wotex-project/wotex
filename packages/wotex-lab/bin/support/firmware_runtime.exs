defmodule Wotex.Lab.Check.FirmwareRuntime do
  @moduledoc false

  @arm_hard_float "/lib/ld-linux-armhf.so.3\0"
  @aarch64 "/lib/ld-linux-aarch64.so.1\0"

  @doc "Checks the packaged BEAM ELF header and its unique PT_INTERP entry."
  @spec check!(binary(), String.t()) :: :ok
  def check!(bytes, abi) do
    {offset, count, width, expected} = header!(bytes, abi)

    with true <- count in 1..128 and offset + count * width <= byte_size(bytes),
         table = binary_part(bytes, offset, count * width),
         [location] <- interpreters(table, width),
         {start, length} <- location,
         true <- length == byte_size(expected) and start + length <= byte_size(bytes),
         ^expected <- binary_part(bytes, start, length) do
      :ok
    else
      _ -> raise "invalid firmware runtime interpreter"
    end
  end

  # The selected systems ship little-endian PIE executables. Check the ELF
  # class and machine together. ARM32 must also carry EABI5 and hard float.
  defp header!(
         <<0x7F, "ELF", 1, 1, 1, _::binary-size(9), 3::little-16, 40::little-16, 1::little-32,
           _::32, offset::little-32, _::32, flags::little-32, 52::little-16, 32::little-16,
           count::little-16, _::binary-size(6), _::binary>>,
         "gnueabihf"
       )
       when offset >= 52 and Bitwise.band(flags, 0xFF000600) == 0x05000400 do
    {offset, count, 32, @arm_hard_float}
  end

  defp header!(
         <<0x7F, "ELF", 2, 1, 1, _::binary-size(9), 3::little-16, 183::little-16, 1::little-32,
           _::64, offset::little-64, _::64, 0::32, 64::little-16, 56::little-16, count::little-16,
           _::binary-size(6), _::binary>>,
         "gnu"
       )
       when offset >= 64 do
    {offset, count, 56, @aarch64}
  end

  defp header!(_, _), do: raise("unexpected firmware runtime architecture")

  defp interpreters(table, 32) do
    for <<3::little-32, offset::little-32, _::64, size::little-32, _::96 <- table>>,
      do: {offset, size}
  end

  defp interpreters(table, 56) do
    for <<3::little-32, _::32, offset::little-64, _::128, size::little-64, _::128 <- table>>,
      do: {offset, size}
  end
end
