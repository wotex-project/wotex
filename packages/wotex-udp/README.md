# Wotex UDP

Send and receive UDP packets with limits on size, time and memory.

Use it to build a protocol on top of UDP. It opens sockets, applies limits and cleans up
after itself. It does not look inside packets, resolve names, match replies to requests or
send anything again; your protocol does that.

## Installation

Wotex UDP 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex_udp, "~> 0.1"}
  ]
end
```

## Send and receive

This example sends a packet to itself:

```elixir
alias Wotex.UDP
alias Wotex.UDP.{Config, Endpoint}

{:ok, local} = Endpoint.bind({127, 0, 0, 1}, 0)
{:ok, config} = Config.new(local: local)
{:ok, socket} = UDP.open(config)

{:ok, %{port: port}} = UDP.local(socket)
{:ok, destination} = Endpoint.unicast({127, 0, 0, 1}, port)

:ok = UDP.send(socket, destination, "hello", 100)
{:ok, datagram} = UDP.recv(socket, 100)
"hello" = datagram.data

:ok = UDP.close(socket)
```

The last argument of `send/4` and `recv/2` is a timeout in milliseconds. Port 0 lets the
system choose a free port. `datagram.source` is the sender's address, which can be forged.

`:ok` from `send/4` means that your computer accepted the packet, not that it arrived.

## Keep a socket open

A socket closes when the process that opened it ends. For a socket that several processes
share, put it under your supervisor:

```elixir
{:ok, supervisor} = Supervisor.start_link([UDP.child_spec(config)], strategy: :one_for_one)
[{_, owner, _, _}] = Supervisor.which_children(supervisor)
{:ok, shared} = UDP.handle(owner)
{:ok, _} = UDP.local(shared)
```

It is not restarted by default, because the network may have changed. If you choose to
restart it, get a new handle each time; the old one returns `:stale_handle` or
`:owner_lost`.

## Limits

| Option | Default | Limits |
| --- | --- | --- |
| `max_datagram_bytes` | 1,472 | Size of one packet |
| `max_batch_datagrams` | 32 | Packets for one `recv_batch/3` |
| `max_pending_calls` | 32 | Calls waiting at the same time |
| `max_queued_send_bytes` | 65,536 | Data waiting to be sent |
| `max_timeout_ms` | 60,000 | Timeout of one call |

When a limit is reached, you get `:overload` immediately and nothing is sent. A packet
that is too large is dropped with an error. The system can also drop packets on its own,
without telling anyone.

`Wotex.UDP.Config` describes every option.

## Broadcast and multicast

Both are off by default. Turn on what you need, and name the network interface for
multicast:

```elixir
{:ok, any} = Endpoint.bind({0, 0, 0, 0}, 0)

{:ok, config} =
  Config.new(local: any, multicast: true, multicast_interface: {192, 0, 2, 10})

{:ok, group} = Endpoint.multicast({239, 0, 0, 1}, 5000)
```

Then receive from a group with `Wotex.UDP.join/3`, and stop with `Wotex.UDP.leave/3`.

- One socket sends at most 32 broadcast and multicast packets, and 65,536 bytes, each
  second. `max_group_sends_per_second` and `max_group_bytes_per_second` change this.
- If the interface disappears, the socket closes. Close it yourself when you notice that
  the network changed.
- Never reply automatically to an unknown sender. Someone could use you to flood another
  computer.
- After you leave a group, a packet that was already waiting gives
  `:membership_mismatch`. On Linux, open a new socket before you join the same group again.

## Performance

`mix bench --package wotex-udp` measures sending and receiving on one computer. See the
[results](https://github.com/wotex-project/wotex/blob/main/packages/wotex-udp/bench/output/loopback.md).
They say nothing about a real network.

## Development

Run commands from the repository root:

```console
mix pkg wotex-udp test test/wotex/udp/transport_test.exs
mix check.fast --package wotex-udp
mix pkg wotex-udp check --no-retry
```

The [specification](../../docs/packages/wotex-udp/specs/WUD.01-datagram-transport.md) has
every rule, and the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-udp/specs/catalogue.yaml)
says what is implemented and tested.

## License

[Apache-2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex-udp/LICENSE)
