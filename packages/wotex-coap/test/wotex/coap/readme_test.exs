defmodule Wotex.CoAP.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.CoAP.Codec

  @readme Path.expand("../../../README.md", __DIR__)

  setup do
    {:ok, socket} = :gen_udp.open(0, [:binary, active: false, ip: {127, 0, 0, 1}])
    {:ok, port} = :inet.port(socket)
    device = start_supervised!({Task, fn -> serve(socket) end})
    :ok = :gen_udp.controlling_process(socket, device)
    %{port: port}
  end

  test "the read and write example talks to a device", %{port: port} do
    binding = run("Wotex.CoAP.put", port)
    assert binding[:links] == [%{href: "/temperature", attributes: [{"obs", true}]}]
    assert %{code: 69, payload: "20.5"} = binding[:reading]
    assert %{code: 68} = binding[:reply]
    refute Process.alive?(binding[:session].pid)
  end

  test "the subscription example receives the current value", %{port: port} do
    assert run("Wotex.CoAP.subscribe", port, "value = receive")[:value] == "20.5"
  end

  test "the security example builds a key that inspection hides" do
    {_, binding} = Code.eval_string(example("Security.new"))
    assert binding[:security].mode == :dtls_psk
    refute inspect(binding[:security]) =~ inspect(binding[:security].key)
  end

  defp run(marker, port, receive \\ "receive") do
    {_, binding} =
      marker
      |> example()
      |> String.replace("5683", Integer.to_string(port))
      |> String.replace(~r/^receive/m, receive)
      |> Code.eval_string()

    binding
  end

  defp example(marker) do
    ~r/```elixir\n(.*?)```/s
    |> Regex.scan(File.read!(@readme), capture: :all_but_first)
    |> List.flatten()
    |> Enum.find(&(&1 =~ marker))
  end

  defp serve(socket) do
    {:ok, {host, port, bytes}} = :gen_udp.recv(socket, 0)
    {:ok, request} = Codec.decode(bytes)
    {code, options, payload} = answer(request.code, Codec.option(request, 11), request)
    reply = %{request | type: :ack, code: code, options: options, payload: payload}
    {:ok, bytes} = Codec.encode(reply)
    :ok = :gen_udp.send(socket, host, port, bytes)
    serve(socket)
  end

  defp answer(1, [".well-known", "core"], _), do: {69, [{12, <<40>>}], "</temperature>;obs"}
  defp answer(3, ["target"], %{payload: "21"}), do: {68, [], ""}

  defp answer(1, ["temperature"], request) do
    observe = if Codec.option(request, 6) == [<<>>], do: [{6, <<1>>}], else: []
    {69, [{12, <<>>} | observe], "20.5"}
  end
end
