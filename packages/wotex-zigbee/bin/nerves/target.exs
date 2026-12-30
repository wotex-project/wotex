defmodule Wotex.Zigbee.Check.Nerves.Target do
  @moduledoc false

  alias Wotex.Zigbee.Check.Qualification.Contract

  # Portable Nerves systems 2.1.2. The two AArch64 runtimes differ.
  @aarch64 %{
    platform: "linux/arm64",
    architecture: "aarch64-buildroot-linux-gnu",
    loader: "ld-linux-aarch64.so.1",
    loader_pin: "ed961cc2cb7bb6985e2ea7e2e4dc10ba811e8f4a2491708f595930a1582f1a17",
    libc: "fff8bb8be45d0e6285704c204f4d377c949beffe598a6e4ded6c2fa1c5dbf73c"
  }
  @targets %{
    "rpi5" =>
      Map.put(@aarch64, :beam, "3af7a3c6f930f5896b690698743140290b07c87a516b8e58a42787bfe1ae480e"),
    "rpi3" => %{
      platform: "linux/arm/v7",
      architecture: "arm-buildroot-linux-gnueabihf",
      loader: "ld-linux-armhf.so.3",
      loader_pin: "60e248d76f01481e196e46a84f11de7297a22172cb6554b891d5c3f3853fca0a",
      libc: "f8fa87d0dd4cdbbe94d3df95cccad696589854899a305018a70d289eb6e5ec05",
      beam: "cf1d69c6bfe0c74ba6eec7334136dae25df02029883178934c2bf721df505674"
    },
    "rpi4" =>
      Map.put(@aarch64, :beam, "a6e98774fc46c39da88be29ecbd7b2106b5293551ef15f4ebbabc178306165f5")
  }

  @spec fetch!(String.t()) :: map()
  def fetch!(name), do: @targets[name] || raise(ArgumentError, "unknown Nerves target")

  @spec create!(Path.t()) :: :ok
  def create!(workspace) do
    mount!(workspace)
    Contract.create!(workspace)
  end

  @spec mount!(Path.t()) :: Path.t()
  def mount!(path) do
    unless Path.expand(path) == path and not String.contains?(path, [",", ":", "\"", "\n", "\r"]) do
      raise ArgumentError, "expected an absolute mount path without option delimiters"
    end

    path
  end

  @spec driver?(map(), binary()) :: boolean()
  def driver?(
        target,
        <<127, "ELF", class, 1, 1, _::88, machine::little-16, _::128, flags::little-32, _::binary>> =
          bytes
      ) do
    match =
      case target.platform do
        "linux/arm64" -> class == 2 and machine == 183
        "linux/arm/v7" -> class == 1 and machine == 40 and Bitwise.band(flags, 0x600) == 0x400
      end

    match and :binary.match(bytes, "/lib/" <> target.loader <> <<0>>) != :nomatch
  end

  def driver?(_, _), do: false

  @spec receipt!(binary(), pos_integer(), String.t()) :: map()
  def receipt!(bytes, count, driver) do
    expected = %{
      "tests" => count,
      "driver_sha256" => driver,
      "wotex_zigbee" => 61,
      "circuits_uart" => 8
    }

    unless Contract.decode(bytes) === expected, do: raise(ArgumentError, "unexpected guest receipt")
    expected
  end
end
