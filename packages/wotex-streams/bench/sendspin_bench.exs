alias Wotex.Streams.{Sendspin, Session}

sample = JSON.decode!(File.read!("priv/vectors/session.json"))
fixture = JSON.decode!(File.read!("priv/vectors/sendspin.json"))
pin = Sendspin.registration()
approval = fixture["approval"]
observation = fixture["observation"]
lost = put_in(observation, ["player", "availability"], "unavailable")
basis = approval["basis"]
clock = approval["clock_epoch"]
connection = approval["association"]["connection_ref"]

limits =
  Map.merge(sample["limits"], %{
    "max_frame_bytes" => 4800,
    "max_stream_queue_bytes" => 4800,
    "max_total_queue_bytes" => 4800,
    "guard_poll_ms" => 500
  })

descriptor = approval["descriptor"]
[track] = descriptor["tracks"]

stream = %{
  hd(sample["status"]["streams"])
  | "format_ref" => track["format_ref"],
    "source_clock" => track["clock"]
}

initial = %{sample["status"] | "profile" => pin["profile"], "streams" => [stream]}

first = hd(fixture["chunks"])
samples = for i <- 0..1199, into: <<>>, do: <<i::signed-little-16, -i::signed-little-16>>
body = Base.decode16!(first["header_hex"], case: :lower) <> samples
epoch = approval["stream_epoch"]
filter = approval["association"]["clock_ref"]
receipt = %{"clock_epoch" => clock, "monotonic_us" => "0"}

[open, start, close] =
  for {op, n} <- Enum.with_index(~w(open start close), 1) do
    %{sample["control"] | "request_id" => op, "request_sequence" => to_string(n), "operation" => op}
  end

ports = fn current ->
  %{
    observe: fn
      _, "receive" -> {:ok, current, 20_000_000}
      _, _ -> {:ok, observation, 20_000_000}
    end,
    project: fn _, ^filter, 1_000_000 -> {:ok, filter, 1_000_000, 200_000} end,
    release: fn ^connection, %{local_only: true} -> :ok end
  }
end

install = fn current ->
  Sendspin.install(pin, descriptor, limits, approval, ports.(current))
end

cycle = fn current ->
  {:ok, binding} = install.(current)

  options =
    Map.merge(binding, %{
      owner: self(),
      receiver: self(),
      producer: self(),
      restart: :temporary,
      descriptor: descriptor,
      limits: limits,
      initial_status: initial,
      basis: basis,
      lease_ms: 10_000,
      clock: fn -> {clock, 0} end,
      clock_epoch: clock,
      guard: fn _ -> {:ok, basis, 20_000_000} end,
      next_epochs: fn _ -> :error end
    })

  {:ok, supervisor} = Supervisor.start_link([Session.child_spec(options)], strategy: :one_for_one)

  try do
    [{_, pid, :worker, _}] = Supervisor.which_children(supervisor)
    {:ok, _} = Session.control(pid, open)
    {:ok, _} = Session.control(pid, start)

    if current == observation do
      {:ok, %{"play_time_us" => "200000"}} =
        Sendspin.ingest(pid, body, connection, epoch, receipt)

      receive do
        {:wotex_frame, ^pid, token, %{"payload" => ^samples}} -> :ok = Session.release(pid, token)
      after
        1000 -> raise "missing message"
      end

      {:ok, %{"disposition" => "closed"}} = Session.control(pid, close)
    else
      {:error, %{"code" => "unauthorized"}} = Sendspin.ingest(pid, body, connection, epoch, receipt)
    end
  after
    Supervisor.stop(supervisor)
  end
end

Benchee.run(
  %{
    "validate attachment" => fn -> {:ok, _} = install.(observation) end,
    "one chunk and close" => fn -> cycle.(observation) end,
    "retire on withdrawal" => fn -> cycle.(lost) end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/sendspin.md",
     title: "# Local Sendspin player receipt",
     description:
       "Each cycle validates a supervised session, opens it, starts local receipt, offers one 4,813-byte player body and retires the attachment. Successful delivery releases the 4,800 sample bytes. Withdrawal refuses the offer before projection. The peer observations and clocks are fixed. Memory covers the measuring process. No network, pairing or playback time is included."}
  ]
)
