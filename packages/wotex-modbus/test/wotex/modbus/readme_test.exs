defmodule Wotex.Modbus.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Modbus.{Mapping, TestPeer}

  @readme Path.expand("../../../README.md", __DIR__)

  test "the client example reads and writes the registers it names" do
    test = self()

    {peer, port} =
      TestPeer.start(fn _, 1, request ->
        send(test, {:request, request})
        respond(request)
      end)

    {_, binding} =
      "elixir"
      |> example("Wotex.Modbus.connect")
      |> String.replace("1502", Integer.to_string(port))
      |> Code.eval_string()

    Task.await(peer)
    assert %{status: 1, speed: 900, temperature: 21.5} = Map.new(binding)
    assert_received {:request, <<3, 0::16, 2::16>>}
    assert_received {:request, <<3, 10::16, 2::16>>}
    assert_received {:request, <<6, 1::16, 1200::16>>}
  end

  test "the Form reads the same registers as the client example" do
    form = JSON.decode!(example("json", "modv:entity"))
    assert {:ok, mapping} = Mapping.command(form, :readproperty)
    assert %{offset: 10, quantity: 2, unit_id: 1} = mapping.command.address
    assert {:ok, 21.5} = Mapping.decode(mapping, [0x41AC, 0])
  end

  defp respond(<<3, 0::16, 2::16>>), do: <<3, 4, 1::16, 900::16>>
  defp respond(<<3, 10::16, 2::16>>), do: <<3, 4, 21.5::float-32>>
  defp respond(<<6, _::32>> = echo), do: echo

  defp example(language, marker) do
    ~r/```#{language}\n(.*?)```/s
    |> Regex.scan(File.read!(@readme), capture: :all_but_first)
    |> List.flatten()
    |> Enum.find(&(&1 =~ marker))
  end
end
