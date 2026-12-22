defmodule Wotex.BLE.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.BLE.NativeFixture

  @readme Path.expand("../../../README.md", __DIR__)

  # The scripted host stands in for BlueZ, so this checks the calls and their
  # results, not Bluetooth itself.
  test "the README examples read, write and follow a battery level" do
    {options, record} =
      NativeFixture.options(%{
        "characteristics" => 1,
        "flags" => ["read", "write", "notify"],
        "value" => <<88>>,
        "early" => [<<87>>]
      })

    {_, binding} =
      examples()
      |> Enum.join("\n")
      |> String.replace(~r/^receive/m, "change = receive")
      |> String.replace("unix:path=/run/dbus/system_bus_socket", options[:bus_address])
      |> Code.eval_string(
        host: %{path: options[:executable], sha256: options[:executable_sha256]},
        guardian: %{path: options[:guardian], sha256: options[:guardian_sha256]}
      )

    assert binding[:percent] == 88
    assert binding[:change] == 87

    assert ["open", "discover", "read", "write", "subscribe", "unsubscribe", "close"] =
             NativeFixture.operations(record)
  end

  defp examples do
    ~r/```elixir\n(.*?)```/s
    |> Regex.scan(File.read!(@readme), capture: :all_but_first)
    |> List.flatten()
    |> Enum.reject(&(&1 =~ "def deps"))
  end
end
