defmodule Wotex.BLE.Check.Provisioned.Witness do
  @moduledoc false

  @socket {:local, ~c"/run/b06/control"}
  @commands %{
    status: "S",
    hold: "H",
    release: "R",
    pause_read: "P",
    complete: "C",
    notify: "N",
    finish: "Q"
  }

  @spec sample(atom()) :: map()
  def sample(action \\ :status) do
    command = Map.fetch!(@commands, action)
    options = [:binary, active: false, packet: :line, packet_size: 32_768, send_timeout: 1000]
    {:ok, socket} = :gen_tcp.connect(@socket, 0, options, 1000)

    try do
      :ok = :gen_tcp.send(socket, command)
      {:ok, bytes} = :gen_tcp.recv(socket, 0, 1000)

      %{
        "events" => events,
        "senders" => senders,
        "subscriptions" => subscriptions,
        "pending" => pending,
        "reading" => reading,
        "value" => value
      } = raw = JSON.decode!(bytes)

      6 = map_size(raw)

      true =
        length(events) <= 256 and is_boolean(pending) and is_boolean(reading) and value in 0..255

      true = senders == Enum.sort(Enum.uniq(senders))
      true = subscriptions == Enum.sort(Enum.uniq(subscriptions))
      [] = subscriptions -- senders

      %{
        events: events,
        senders: senders,
        subscriptions: subscriptions,
        pending: pending,
        reading: reading,
        value: value
      }
    after
      :gen_tcp.close(socket)
    end
  end

  @spec await!((map() -> boolean()), integer()) :: map()
  def await!(predicate, deadline) do
    observed = sample()
    true = now() < deadline

    if predicate.(observed) do
      observed
    else
      Process.sleep(10)
      await!(predicate, deadline)
    end
  end

  @spec now() :: integer()
  def now, do: System.monotonic_time(:millisecond)

  @spec since!(map(), map()) :: [map()]
  def since!(previous, current) do
    {seen, next} = Enum.split(current.events, length(previous.events))
    true = seen == previous.events
    next
  end

  @spec idle!() :: map()
  def idle! do
    %{pending: false, reading: false, subscriptions: [], senders: []} = sample()
  end
end
