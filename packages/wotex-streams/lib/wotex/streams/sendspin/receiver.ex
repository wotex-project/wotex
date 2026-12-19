defmodule Wotex.Streams.Sendspin.Receiver do
  @moduledoc false
  @behaviour Wotex.Streams.Binding

  alias Wotex.Streams.{Authority, Binding, Delivery, Ledger, Schema, Worker}
  alias Wotex.Streams.Sendspin.Packet

  @range -9_223_372_036_854_775_808..9_223_372_036_854_775_807

  @doc false
  @spec guard(pid(), function(), binary(), function(), map()) :: (String.t() ->
                                                                    {:ok, binary(), integer()}
                                                                    | :error)
  def guard(session, authorize, basis, observe, expected) do
    fn operation ->
      with {:ok, ^basis, until} when until in @range <- authorize.(operation),
           {:ok, ^expected, expires} when expires in @range <- observe.(session, operation) do
        {:ok, basis, min(until, expires)}
      else
        _ -> :error
      end
    end
  end

  @impl Binding
  def prepare({_, approval, ports}, _, _) do
    association = approval["association"]

    {:ok,
     %{
       connection: association["connection_ref"],
       clock: association["clock_ref"],
       project: ports.project,
       release: ports.release,
       previous: nil
     }}
  end

  @impl Binding
  def open(handle, _, _), do: {:ok, handle}

  @impl Binding
  def control(_, original, context),
    do: {:ok, Ledger.result(context.status, original, "reported", nil)}

  @impl Binding
  def status(_, context), do: {:ok, context.status}

  @impl Binding
  def close(handle, context) do
    case handle.release.(handle.connection, context) do
      :ok -> {:ok, Ledger.result(context.status, context.original, "closed", nil)}
      _ -> Schema.error("cleanup_unconfirmed")
    end
  end

  @impl Binding
  def send_frame(_, _, _), do: Schema.error("unsupported_operation")

  @doc false
  @spec receive_chunk(map(), term(), integer()) :: tuple()
  def receive_chunk(%{status: %{"state" => "active"}} = state, value, deadline) do
    with :ok <- Packet.validate(value, state.options.limits),
         {:ok, checked} <- Authority.check(state, "receive", deadline, nil, 0) do
      admit(checked, value)
    else
      {:error, %{"code" => "invalid_input"}} = error -> {:reply, error, state}
      error -> {:stop, :normal, error, state}
    end
  end

  def receive_chunk(state, _, _), do: {:reply, Schema.error("unsupported_operation"), state}

  defp admit(state, value) do
    with {:ok, chunk} <- Packet.read(state, value),
         {:ok, stream} <- Delivery.admit(state, chunk.frame, :receive) do
      project(state, chunk, stream)
    else
      :duplicate ->
        [stream] = state.status["streams"]
        {:reply, Schema.error("original_retired"), Delivery.duplicate(state, stream)}

      error ->
        {:reply, error, state}
    end
  end

  # Treat projection as a separate consumer call. No handoff can use an
  # observation made only before the filter ran.
  defp project(state, chunk, stream) do
    %{clock: clock, project: callback} = state.handle
    session = self()
    ticks = chunk.ticks

    case Worker.run(state.cutoff, state.monitors, fn -> callback.(session, clock, ticks) end) do
      {:done, {:ok, ^clock, ^ticks, play}} when play in @range ->
        recheck(state, chunk, stream, play)

      :lost ->
        {:stop, :normal, Schema.error("source_lost"), state}

      :timeout ->
        {:stop, :normal, Schema.error("deadline"), state}

      _ ->
        {:stop, :normal, Schema.error("clock_lost"), state}
    end
  end

  defp recheck(state, chunk, stream, play) do
    case Authority.check(state, "receive", state.cutoff, state.due, 0) do
      {:ok, checked} -> deliver(checked, chunk, stream, play)
      error -> {:stop, :normal, error, state}
    end
  end

  defp deliver(state, chunk, stream, play) do
    case Packet.timing(state, chunk, play) do
      {:ok, timing} ->
        previous = %{ticks: chunk.ticks, sequence: chunk.sequence, at: chunk.at, play: play}
        next = put_in(state.handle.previous, previous)
        {:reply, {:ok, timing}, Delivery.accept(next, stream, chunk.frame, :receive)}

      {:error, %{"code" => "deadline"}} = error ->
        {:reply, error, state}

      error ->
        {:stop, :normal, error, state}
    end
  end
end
