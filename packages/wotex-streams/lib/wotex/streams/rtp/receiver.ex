defmodule Wotex.Streams.RTP.Receiver do
  @moduledoc false
  @behaviour Wotex.Streams.Binding

  alias Wotex.Streams.{Authority, Binding, Delivery, Ledger, Schema}
  alias Wotex.Streams.RTP.Packet

  @impl Binding
  def prepare({_, source}, _, _) do
    {:ok, %{source: source, sequence: nil, ticks: nil, report: nil, last: nil}}
  end

  @impl Binding
  def open(handle, _, _), do: {:ok, handle}

  @impl Binding
  def control(_, original, context),
    do: {:ok, Ledger.result(context.status, original, "reported", nil)}

  @impl Binding
  def status(_, context), do: {:ok, context.status}

  @impl Binding
  def close(_, context), do: {:ok, Ledger.result(context.status, context.original, "closed", nil)}

  @impl Binding
  def send_frame(_, _, _), do: Schema.error("unsupported_operation")

  @doc false
  @spec receive_packet(map(), term(), integer()) :: tuple()
  def receive_packet(%{status: %{"state" => "active"}} = state, value, deadline) do
    with :ok <- Packet.validate(value, state.options.limits),
         {:ok, checked} <- Authority.check(state, "receive", deadline, nil, 0) do
      deliver(checked, Packet.read(checked, value))
    else
      {:error, %{"code" => "invalid_input"}} = error -> {:reply, error, state}
      error -> {:stop, :normal, error, state}
    end
  end

  def receive_packet(state, _, _), do: {:reply, Schema.error("unsupported_operation"), state}

  defp deliver(state, {:media, frame, result, handle}) do
    case Delivery.admit(state, frame, :receive) do
      {:ok, stream} ->
        next = Delivery.accept(%{state | handle: handle}, stream, frame, :receive)
        {:reply, {:ok, result}, next}

      error ->
        {:reply, error, state}
    end
  end

  defp deliver(state, {:report, report, handle}),
    do: {:reply, {:ok, report}, %{state | handle: handle}}

  defp deliver(state, :duplicate) do
    [stream] = state.status["streams"]
    {:reply, Schema.error("original_retired"), Delivery.duplicate(state, stream)}
  end

  defp deliver(state, error), do: {:reply, error, state}
end
