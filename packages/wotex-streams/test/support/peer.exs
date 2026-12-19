defmodule Wotex.Streams.Peer do
  @moduledoc false

  @behaviour Wotex.Streams.Binding

  @impl Wotex.Streams.Binding
  def prepare(port, _, context), do: reply(port, :prepare, context, {:ok, port})

  @impl Wotex.Streams.Binding
  def open(port, _, context), do: reply(port, :open, context, {:ok, port})

  @impl Wotex.Streams.Binding
  def control(port, original, context) do
    reply(port, original["operation"], context, {:ok, result(original, context, "reported")})
  end

  @impl Wotex.Streams.Binding
  def send_frame(port, frame, context),
    do: reply(port, :send, context, {:ok, byte_size(frame["payload"])})

  @impl Wotex.Streams.Binding
  def status(port, context), do: reply(port, :status, context, {:ok, context.status})

  @impl Wotex.Streams.Binding
  def close(port, context) do
    reply(port, :close, context, {:ok, result(context.original, context, "closed")})
  end

  defp result(original, context, disposition) do
    Map.merge(Map.take(original, ~w(request_id request_sequence)), %{
      "session_epoch" => context.status["session_epoch"],
      "session_id" => context.status["session_id"],
      "status" => context.status,
      "disposition" => disposition,
      "error" => nil
    })
  end

  defp reply({observer, handler}, op, context, normal) do
    send(observer, {:port, op, self(), context.local_only})
    if is_function(handler, 3), do: handler.(op, context, normal), else: handler.(op, normal)
  end
end
