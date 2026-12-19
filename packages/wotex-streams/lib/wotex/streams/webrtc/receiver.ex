defmodule Wotex.Streams.WebRTC.Receiver do
  @moduledoc false
  @behaviour Wotex.Streams.Binding

  alias Wotex.Streams.{Binding, Ledger, Schema}

  @range -9_223_372_036_854_775_808..9_223_372_036_854_775_807

  @doc false
  @spec guard(pid(), function(), binary(), function(), [map()]) :: (String.t() ->
                                                                      {:ok, binary(), integer()}
                                                                      | :error)
  def guard(session, authorize, basis, observe, expected) do
    fn operation ->
      with {:ok, ^basis, until} when until in @range <- authorize.(operation),
           {:ok, actual, expires} when expires in @range <- observe.(session, operation),
           true <- actual in expected do
        {:ok, basis, min(until, expires)}
      else
        _ -> :error
      end
    end
  end

  @impl Binding
  def prepare({_, approval, ports}, _, _) do
    {:ok, {approval["association"]["connection_ref"], ports.release}}
  end

  @impl Binding
  def open(handle, _, _), do: {:ok, handle}

  @impl Binding
  def control(_, original, context),
    do: {:ok, Ledger.result(context.status, original, "reported", nil)}

  @impl Binding
  def status(_, context), do: {:ok, context.status}

  @impl Binding
  def close({connection, release}, context) do
    case release.(connection, context) do
      :ok -> {:ok, Ledger.result(context.status, context.original, "closed", nil)}
      _ -> Schema.error("cleanup_unconfirmed")
    end
  end

  @impl Binding
  def send_frame(_, _, _), do: Schema.error("unsupported_operation")
end
