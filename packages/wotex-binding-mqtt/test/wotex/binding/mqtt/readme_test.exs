defmodule Wotex.Binding.MQTT.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Binding.MQTT.Test.RequestFactory
  alias Wotex.Binding.MQTT.Transport

  @readme Path.expand("../../../../README.md", __DIR__)

  # The connection module that the README leaves to the reader.
  defmodule Broker do
    @moduledoc false

    @message %{payload: "21.5", topic: "things/value", qos: 1, retained: true}

    @spec publish(module(), String.t(), binary(), keyword()) :: :ok
    def publish(_, topic, payload, options) do
      send(self(), {:published, topic, payload, options})
      :ok
    end

    @spec read_retained(module(), [String.t()], pos_integer()) :: {:ok, map()}
    def read_retained(_, ["things/value"], 2_000), do: {:ok, @message}

    @spec subscribe(module(), [String.t()], (map() -> term())) :: {:ok, :subscription}
    def subscribe(_, ["things/value"], deliver) do
      deliver.(@message)
      {:ok, :subscription}
    end

    @spec unsubscribe(module(), term()) :: :ok
    def unsubscribe(_, :subscription), do: :ok
  end

  test "the README adapter publishes, reads and subscribes" do
    config = config()
    context = RequestFactory.execution_context()

    write = RequestFactory.request(:writeproperty, input: 21)
    assert {:ok, %{status: :accepted}} = Transport.request(write, context, config)
    assert_received {:published, "things/value", "21", qos: 0, retain: false}

    read = RequestFactory.request(:readproperty, form: form("readproperty"))
    assert {:ok, %{status: :ok, payload: 21.5}} = Transport.request(read, context, config)

    observe = RequestFactory.request(:observeproperty, form: form("observeproperty"))
    assert {:ok, handle} = Transport.subscribe(observe, self(), context, config)
    assert_received {:wotex_transport_frame, frame}

    assert {:ok, 21.5, %{topic: "things/value", retained: true}} =
             Transport.decode_frame(frame, observe, config)

    stop = RequestFactory.request(:unobserveproperty, form: form("unobserveproperty"))
    assert :ok = Transport.unsubscribe(handle, stop, context, config)
  end

  defp form(operation) do
    %{
      "href" => "mqtt://broker.example",
      "op" => operation,
      "mqv:retain" => true,
      "mqv:filter" => "things/value"
    }
  end

  defp config do
    [adapter, setup] =
      ~r/```elixir\n(.*?)```/s
      |> Regex.scan(File.read!(@readme), capture: :all_but_first)
      |> List.flatten()
      |> Enum.reject(&(&1 =~ "def deps"))
      |> Enum.map(&String.replace(&1, "MyApp", inspect(__MODULE__)))

    Code.eval_string(adapter)
    {_, binding} = Code.eval_string(setup)
    binding[:mqtt]
  end
end
