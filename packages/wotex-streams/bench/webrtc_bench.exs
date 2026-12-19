alias Wotex.Streams.{Session, WebRTC}

sample = JSON.decode!(File.read!("priv/vectors/session.json"))
fixture = JSON.decode!(File.read!("priv/vectors/webrtc.json"))
pin = WebRTC.registration()
approval = fixture["approval"]
observation = fixture["observation"]
lost = put_in(observation, ["native", "ice"], "failed")
basis = approval["basis"]
clock = approval["clock_epoch"]
connection = approval["association"]["connection_ref"]

limits =
  Map.merge(sample["limits"], %{
    "max_frame_bytes" => 1024,
    "max_stream_queue_bytes" => 1024,
    "max_total_queue_bytes" => 1024,
    "guard_poll_ms" => 500
  })

track = %{
  "id" => approval["stream_id"],
  "role" => hd(pin["roles"]),
  "format_ref" => hd(pin["format_contracts"]),
  "clock" => nil,
  "maximum_frame_bytes" => 1024
}

descriptor = %{
  sample["descriptor"]
  | "direction" => "receive",
    "profile" => pin["profile"],
    "tracks" => [track]
}

stream = %{
  hd(sample["status"]["streams"])
  | "format_ref" => track["format_ref"],
    "source_clock" => nil
}

initial = %{sample["status"] | "profile" => pin["profile"], "streams" => [stream]}

frame =
  Map.merge(sample["frame"], %{"payload" => :binary.copy(<<0, 255>>, 512), "source_ticks" => nil})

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
    release: fn ^connection, %{local_only: true} -> :ok end
  }
end

install = fn current ->
  WebRTC.install(pin, descriptor, limits, approval, ports.(current))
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
      :ok = Session.ingest(pid, frame)

      receive do
        {:wotex_frame, ^pid, token, ^frame} -> :ok = Session.release(pid, token)
      after
        1000 -> raise "missing message"
      end

      {:ok, %{"disposition" => "closed"}} = Session.control(pid, close)
    else
      {:error, %{"code" => "unauthorized"}} = Session.ingest(pid, frame)
    end
  after
    Supervisor.stop(supervisor)
  end
end

Benchee.run(
  %{
    "validate attachment" => fn -> {:ok, _} = install.(observation) end,
    "one message and close" => fn -> cycle.(observation) end,
    "retire on peer loss" => fn -> cycle.(lost) end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/webrtc.md",
     title: "# Local WebRTC attachment",
     description:
       "Cycles include validation, supervision, open, start, a 1,024-byte handoff attempt and retirement. The clock and both peer observations are fixed. Memory covers the measuring process. No signaling or network time."}
  ]
)
