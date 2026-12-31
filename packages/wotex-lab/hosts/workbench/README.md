# WoTEx Lab Workbench

A web page for trying WoTEx: run an experiment, watch the Things in a room, approve an Action
and download the evidence. It is a Phoenix LiveView application that uses the public functions
of `wotex_lab`. The library itself does not need Phoenix.

| You want to | Read |
| --- | --- |
| Start and use the Workbench | This page |
| Collect metrics, open it to others, or run the container | [Operations](../../../../docs/packages/wotex-lab/workbench-operations.md) |
| Run the browser, documentation and release checks | [Testing](../../../../docs/packages/wotex-lab/workbench-testing.md) |
| Change the Svelte or TypeScript code | [Frontend standard](../../../../docs/packages/wotex-lab/frontend-standard.md) |
| Know what it must do | [WLB.11](../../../../docs/packages/wotex-lab/specs/WLB.11-workbench-and-design-system.md) |

## Start it

From this directory:

```sh
WOTEX_PATH_DEPS=1 mix setup
WOTEX_PATH_DEPS=1 mix seed
WOTEX_PATH_DEPS=1 mix phx.server
```

Open <http://localhost:4000/>. With `WOTEX_PATH_DEPS=1`, the other WoTEx packages come from this
repository. Without it, they come from Hex.

`mix seed` writes the example values for the rooms and for Storybook from `priv/seeds.exs`.
`mix seed --check` only checks that they are current. A room does not start if they are missing
or wrong.

## Use it

Every browser session can have one room with simulated Things. Nobody else sees it, and it is removed
with everything in it when the session ends. There is no database.

Opening or reloading a page starts nothing. You start a room or an experiment yourself.

### The board

`/` shows the room as a board with Things, connections and pins. The other pages open next to it,
and the board stays as it was.

| Page | Contents |
| --- | --- |
| `/experiments` | Three experiments and their input |
| `/runs/:id` | One run, and the Action that waits for approval |
| `/things` | The Things and their Properties |
| `/metrics` | Queries and charts of this room |
| `/evidence` | Downloads |
| `/docs` | The documentation |

To find something on the board, use **Search board** or Command/Control K. **Save layout** keeps
positions and pins for this session. Restored pins are paused until you choose **Resume**.

Opening `/docs` does not start a room. When the built-in Pagefind site is present at startup,
the Workbench shares one index across readers. Each new view checks the local file. If you
replace it, the reader loads the replacement directly until the next start. A missing or
damaged file leaves the Workbench available and shows a message on the documentation page.

### Approve an Action

Running an experiment never approves an Action. The smart-room experiment stops and shows the
Action that it wants to do. It continues only if you approve exactly that Action before it
expires. The room then checks again that its values are fresh and that its rules allow it.

### Measurements and evidence

On `/metrics`, choose a metric and a range, and pin the result. A pin keeps its unit, source, time
range and missing values. If a refresh fails, the older values stay, with their time.

You can freeze the measurements of a session. A frozen capture does not change any more. It has a
digest over the query, source, time range and lost values.

| Limit | Value |
| --- | --- |
| Captures in a room | 8 |
| One capture | 2,000 rows and 256 KiB |
| A report | 1 MiB |
| Preview of a table | 100 rows and 32 columns |
| A chart | 8 series of 2,000 points |
| A request, or a LiveView message | 64 KiB |

### Ask a question

With an AI provider, `/metrics` also has **Ask**. It answers from the values of your room and
shows the charts that it used. Before you send a question, the page says whether data leaves this
computer. Without a provider, you can still use **Build query**. To set one up, see
[Operations](../../../../docs/packages/wotex-lab/workbench-operations.md#ask-questions-on-this-computer).

## Combine different devices in a room

In development and test you can use the [mixed room](../../../../docs/packages/wotex-lab/labs/simulators.md#mixed-room)
to read a thermostat over HTTP, watch a power meter over MQTT and approve a
target on Modbus. Choose local peers with `:mixed_rooms` or independent
routes with `:routed_rooms`. Supply a credential lookup for the meter.
HTTPS and MQTTS can use separate trust roots. All three lists share a
limit of four rooms. The operator chooses the peers and the browser
selects a room by id. End the room before replacing a peer.

## Use a real Modbus device

You can offer up to four Modbus TCP devices as rooms:

```elixir
config :wotex_lab_workbench,
  room_profiles: [
    %{id: "zone", title: "Zone controller", host: {127, 0, 0, 1}, port: 5020, unit_id: 1}
  ]
```

They appear in the menu of the board. The browser can only choose one of these IDs, not an
address. One device belongs to one room at a time. **End room** releases it and does not reset it.

**Modbus TCP has no password and no encryption.** Only use a network that you trust.

The device needs these registers. The numbers start at zero, and each value is a big-endian
`float32` in two registers.

| Value | Registers |
| --- | --- |
| Temperature | Input registers 0–1 |
| Power | Input registers 2–3 |
| Target | Holding registers 0–1 |

`setTarget` writes the target with function 16, after approval. Listing the devices or starting a
room reads nothing from the network. Each request has its own connection and takes at most
1,000 ms. If a read fails, the last value stays, with its time and the error. A device cannot be
observed and has no Events.

## Settings

| Variable | Meaning |
| --- | --- |
| `SECRET_KEY_BASE` | Required in production |
| `PHX_HOST`, `PORT` | Address of the page. Default: `localhost` and `4000` |
| `WOTEX_LAB_WORKBENCH_SESSION_TTL_MS` | How long a session lives after its last command. Default: 30 minutes |
| `WOTEX_LAB_CONTROL_MUTATIONS=1` | Lets the [control API](../../../../docs/packages/wotex-lab/workbench-operations.md#control-api) start and approve runs |
| `WOTEX_LAB_MAUDE` | Path of the Maude program, for the formal experiment |
| `WOTEX_LAB_PROMEX=1` | Collects [metrics](../../../../docs/packages/wotex-lab/workbench-operations.md#collect-metrics) |
| `WOTEX_LAB_EXTERNAL_COLLECTOR=1` | Serves catalogue metrics to a [local reader](../../../../docs/packages/wotex-lab/workbench-operations.md#run-an-external-collector). Requires PromEx, a scrape port and a token. |

Without Maude, the formal experiment says that it is not supported. It never counts as a success.

If an optional setting is wrong or incomplete, the Workbench does not start.

## Work on it

LiveView holds the state and runs the commands. The board, charts, tables and tabs are Svelte
parts that show what the server sends. If one of them fails to load, the page shows plain HTML
instead. A running release needs no Node.

Run all checks:

```sh
WOTEX_PATH_DEPS=1 mix check --no-retry
```

This covers formatting, Credo, Dialyzer, documentation, tests with 90% coverage, dependency
audits, the Svelte and TypeScript checks, the asset build with its size limits, and Storybook.
Lab's own check runs it too.

Svelte and TypeScript code is in `assets/`:

| Directory | Contents |
| --- | --- |
| `primitives` | Buttons, inputs and other basic controls |
| `components` | Larger parts and their stories |
| `design-system` | Colours, sizes, icons and styles |
| `islands` | The connection between LiveView and Svelte |
| `catalogue` | Wrappers for Storybook |

Format it with `pnpm run format` and check it with `pnpm run lint`. You need Node 22.15 or newer.

Storybook shows every part with example data. In development, open
<http://localhost:4000/storybook/islands>. Nothing there sends a decision to a room. Storybook is
not part of a release.
