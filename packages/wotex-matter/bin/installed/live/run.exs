Code.require_file("admission.exs", __DIR__)
Code.require_file("consumer.exs", __DIR__)

defmodule InstalledBridge.Run do
  @moduledoc false

  alias InstalledBridge.Consumer

  @spec run!([String.t()]) :: :ok
  def run!(["measure"]) do
    IO.binwrite(:stdio, "INSTALLED_IDENTITY=" <> Consumer.identity!() <> "\n")
  end

  def run!([mode, pin]) when mode in ["normal", "sanitized"] do
    receipt = Consumer.run!(mode, pin)
    IO.binwrite(:stdio, "INSTALLED_BRIDGE=" <> JSON.encode!(receipt) <> "\n")
  end
end

:ok = InstalledBridge.Run.run!(System.argv())
