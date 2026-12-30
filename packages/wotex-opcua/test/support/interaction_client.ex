defmodule Wotex.OPCUA.InteractionClient do
  @moduledoc false

  @behaviour Wotex.OPCUA.Client
  alias Wotex.OPCUA.Subscription

  @impl Wotex.OPCUA.Client
  def connect(opts) do
    send(opts[:test], :connected)

    {:ok,
     %{
       test: opts[:test],
       namespace_array: opts[:namespaces],
       reply: opts[:reply],
       admission: opts[:admission]
     }}
  end

  @impl Wotex.OPCUA.Client
  def request(h, m, t) do
    send(h.test, {:call, m, t})
    h.reply
  end

  @impl Wotex.OPCUA.Client
  def disconnect(h) do
    send(h.test, :closed)
    :ok
  end

  @impl Wotex.OPCUA.Client
  def subscribe(h, m, pid, _) do
    ref = make_ref()
    send(h.test, {:opened, pid, ref, m})

    case h.admission do
      :reject_filter ->
        {:error, Wotex.OPCUA.Error.new(:remote_error)}

      {:early, value, metadata} ->
        send(pid, {:wotex_opcua, ref, {:ok, value, metadata}})
        {:ok, %Subscription{pid: self(), reference: ref, generation: 1}}

      nil ->
        {:ok, %Subscription{pid: self(), reference: ref, generation: 1}}
    end
  end

  @impl Wotex.OPCUA.Client
  def unsubscribe(h, sub, _) do
    send(h.test, {:unsubscribed, sub.reference})
    :ok
  end
end
