Code.require_file("../live/admission.exs", __DIR__)
Code.require_file("../live/consumer.exs", __DIR__)
Code.require_file("peer.exs", __DIR__)
Code.require_file("records.exs", __DIR__)

defmodule InstalledBridge.Independent do
  @moduledoc false

  alias InstalledBridge.{Consumer, Peer}

  @spec run!([String.t()]) :: :ok
  def run!(["measure"]) do
    IO.binwrite(:stdio, "PEER_IDENTITY=" <> Peer.identity!() <> "\n")
  end

  def run!([mode, consumer_pin, peer_pin]) when mode in ["normal", "sanitized"] do
    ^peer_pin = Peer.identity!()
    receipt = Consumer.run!(mode, consumer_pin, &suite!/0)
    ^peer_pin = Peer.identity!()
    result = Map.put(receipt, "controller", peer_pin)
    IO.binwrite(:stdio, "INDEPENDENT_BRIDGE=" <> JSON.encode!(result) <> "\n")
  end

  def run!([mode, consumer_pin, peer_pin, id]) when mode in ["normal", "sanitized"] do
    plan = InstalledBridge.Records.plan!(id)
    ^peer_pin = Peer.identity!()

    receipt =
      Consumer.run!(mode, consumer_pin, fn ->
        Application.put_env(:installed_bridge, :case_id, id)
        Code.require_file("fabrics_test.exs", __DIR__)
        %{total: 1, failures: 0, skipped: 0, excluded: 0} = result = ExUnit.run()
        false = File.exists?("/run/controllers")
        false = File.exists?("/run/window.json")
        result
      end)

    ^peer_pin = Peer.identity!()
    count = Enum.count(plan, fn [who | _] -> who != "host" end)

    report =
      Map.merge(receipt, %{
        "controller" => peer_pin,
        "case" => id,
        "records" => count,
        "cleanup" => "joined",
        "outcome" => "passed"
      })

    IO.binwrite(:stdio, "INDEPENDENT_BRIDGE=" <> JSON.encode!(report) <> "\n")
  end

  defp suite! do
    Code.require_file("bridge_test.exs", __DIR__)
    %{total: 1, failures: 0, skipped: 0, excluded: 0} = result = ExUnit.run()
    false = File.exists?("/run/controller")
    result
  end
end

:ok = InstalledBridge.Independent.run!(System.argv())
