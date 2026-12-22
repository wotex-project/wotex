defmodule Wotex.BACnet.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.BACnet.Device

  @moduletag :capture_log
  @moduletag timeout: 10_000
  @readme Path.expand("../../../README.md", __DIR__)
  @device_port 18_861
  @local_port 18_862

  test "the README examples run against a BACnet device on UDP" do
    test = self()

    device =
      start_supervised!(
        {Task,
         fn ->
           {:ok, socket} =
             :gen_udp.open(@device_port, [:binary, active: false, ip: {127, 0, 0, 1}])

           send(test, :listening)
           serve(socket, test)
         end}
      )

    assert_receive :listening

    {_, binding} =
      examples()
      |> String.replace("local_ip: {192, 0, 2, 10}", "local_ip: :none")
      |> String.replace("47_809", to_string(@local_port))
      |> String.replace("47_808", to_string(@device_port))
      |> String.replace(~r/\{192, 0, 2, \d+\}/, "{127, 0, 0, 1}")
      |> String.replace(~r/^receive/m, "followed = receive")
      |> Code.eval_string()

    assert [%Device{instance: 123, source: {{127, 0, 0, 1}, @device_port}}] = binding[:devices]
    assert [%{property: 85, value: %{type: :real, value: 21.5}}] = binding[:followed]
    assert Process.alive?(device)

    # Read, write, write with priority 8, search, subscribe and unsubscribe.
    assert [12, 15, 15, :who_is, 5, 5] = services()
  end

  # Answers with fixed bytes from the BACnet encoding rules (ASHRAE 135, clause 20).
  defp serve(socket, test) do
    {:ok, {address, port, <<0x81, _, _::16, packet::binary>>}} = :gen_udp.recv(socket, 0)

    reply = fn apdu ->
      frame = <<0x81, 0x0A, byte_size(apdu) + 6::16, 1, 0, apdu::binary>>
      :ok = :gen_udp.send(socket, address, port, frame)
    end

    case packet do
      <<1, 4, 0::4, _::4, _, invoke, service, parameters::binary>> ->
        send(test, {:service, service})
        confirmed(service, invoke, parameters, reply)

      # The client acknowledges the report.
      <<1, _, 0x20, 1, 1>> ->
        :ok

      _ ->
        <<0x10, 8>> = binary_part(packet, byte_size(packet), -2)
        send(test, {:service, :who_is})
        reply.(<<0x10, 0, 0xC4, 8::10, 123::22, 0x22, 1476::16, 0x91, 3, 0x21, 0>>)
    end

    serve(socket, test)
  end

  defp confirmed(12, invoke, parameters, reply),
    do: reply.(<<0x30, invoke, 12, parameters::binary, 0x3E, 0x44, 21.5::float-32, 0x3F>>)

  # A cancellation carries only the identifier and object, so nothing follows them.
  defp confirmed(
         5,
         invoke,
         <<0::4, 1::1, size::3, id::binary-size(size), 0x1C, object::32, _, _::binary>>,
         reply
       ) do
    reply.(<<0x20, invoke, 5>>)

    reply.(
      <<0, 0x05, 1, 1, 0::4, 1::1, size::3, id::binary, 0x1C, 8::10, 123::22, 0x2C, object::32,
        0x3A, 300::16, 0x4E, 9, 85, 0x2E, 0x44, 21.5::float-32, 0x2F, 0x4F>>
    )
  end

  defp confirmed(service, invoke, _, reply), do: reply.(<<0x20, invoke, service>>)

  defp services do
    receive do
      {:service, service} -> [service | services()]
    after
      0 -> []
    end
  end

  defp examples do
    ~r/```elixir\n(.*?)```/s
    |> Regex.scan(File.read!(@readme), capture: :all_but_first)
    |> List.flatten()
    |> Enum.reject(&(&1 =~ "def deps"))
    |> Enum.join("\n")
  end
end
