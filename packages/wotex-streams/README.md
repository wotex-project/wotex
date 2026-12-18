# WoTEx Streams

Use `Wotex.Streams` to validate an explicitly supplied stream description,
frame or delivery report before handing it to a consumer. The optional package
has no application callback, media engine or default protocol connection.

WoTEx Streams 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

## Installation

Use `{:wotex_streams, "~> 0.1.0"}` when that version is available, or select
the library directory from a pinned source revision.

## Validating a frame

Supply string-keyed maps. The package includes a small example with a hex
fixture for the binary payload.

```elixir
path = Application.app_dir(:wotex_streams, "priv/vectors/session.json")
v = JSON.decode!(File.read!(path))
{:ok, limits} = Wotex.Streams.Limits.new(v["limits"])
{:ok, description} = Wotex.Streams.Descriptor.new(v["descriptor"], limits)
frame = Map.put(v["frame"], "payload", Base.decode16!(v["payload_hex"]))
{:ok, checked} = Wotex.Streams.Frame.new(frame, description, limits)
```

The example retains the sender's ticks and the receiver's monotonic clock
separately. A consumer must resolve any clock correlation and decide how to
handle gaps. A successful validation grants no permission to open a source.

## Supervising delivery

Use `Wotex.Streams.Session.child_spec/1` under a consumer supervisor.
Supply local owner, producer and receiver pids and a temporary restart
policy. The installed binding implements `Wotex.Streams.Binding`. It owns
private handles beyond the lifetime of a single callback worker. Its local
release procedure must tolerate loss of the owner at any point.

Only the owner issues `Wotex.Streams.Session.control/2` and
`Wotex.Streams.Session.send_frame/2`. Open prepares the session. Start
admits delivery under the current guard. Renew changes only the local lease.
The producer calls `Wotex.Streams.Session.ingest/2`. After releasing a received
buffer the receiver calls `Wotex.Streams.Session.release/2` with its exact
token. The local profile reserves one call at a time and returns a capacity
error on contention. A caller must reconcile an unknown handoff before
issuing any new control.
