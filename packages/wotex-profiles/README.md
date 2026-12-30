# Wotex Profiles

Describe a device model as data, so that supporting a new sensor does not need new
code.

A profile says what a raw value means: "register 4 is the `sample` Property, its
unit is this, and -1 means that there is no reading". This package checks the
profile and uses it to turn raw values into typed, exact ones. You supply the
profiles and the code that talks to the device.

Reading or matching a profile does not prove that a device is genuine, calibrated
or allowed to be used.

## Installation

Wotex Profiles 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through Elixir
1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex_profiles, "~> 0.1"}
  ]
end
```

## The parts

| Part | Says |
| --- | --- |
| Definition | What a value means: its type, quantity and unit |
| Binding | How a protocol addresses a value, such as a register number |
| Profile | Which values a device model has, and how each maps to the two above |
| Capture | What you read from the actual device to identify its model |

The package names none of these for you. Quantities and device models belong to
your application.

## Interpret a value

This example uses the files in
[`priv/vectors`](https://github.com/wotex-project/wotex/tree/main/packages/wotex-profiles/priv/vectors):

```elixir
read = fn name ->
  path = Application.app_dir(:wotex_profiles, "priv/vectors/#{name}.json")
  path |> File.read!() |> JSON.decode!()
end

limits = read.("limits")

closure = %{
  "definitions" => [read.("industrial-definition")],
  "bindings" => [read.("installed-binding")],
  "contracts" => read.("installed-contracts")
}

{:ok, projection} =
  Wotex.Profiles.Compiler.compile(
    read.("compiler-profile"),
    closure,
    read.("capture"),
    limits
  )

report = %{
  "channel_id" => "sample",
  "profile_sha256" => projection.data["profile_sha256"],
  "binding" => projection.data["binding"],
  "capture_epoch" => projection.data["capture_epoch"],
  "source_ref" => "line-1",
  "source_epoch" => String.duplicate("e", 32),
  "sequence" => nil,
  "source_time" => nil,
  "receipt_time" => %{"epoch" => String.duplicate("f", 32), "monotonic_us" => "1"},
  "continuity" => "baseline",
  "quality" => "usable",
  "quality_reason" => nil,
  "value" => %{"type" => "sint", "value" => "25"}
}

{:ok, proposal} = Wotex.Profiles.Interpreter.project(projection, report, limits)
%{"type" => "sint", "value" => "25"} = proposal["normalized_value"]

next = %{report | "value" => %{"type" => "sint", "value" => "26"}}
{:ok, [^proposal, second]} =
  Wotex.Profiles.Interpreter.project_many(projection, [report, next], limits)
%{"type" => "sint", "value" => "26"} = second["normalized_value"]
```

`compile/4` checks that the device in the capture matches the profile. Use
`Wotex.Profiles.Compiler.check/3` to check a profile without a device.

Use `project_many/3` to share the profile check across one set of readings.
It preserves the order of your list, including repeated channels. Supply
one to `max_channels` reports. The full input and output lists must each
fit your limits. A bad second reading can return an error at
`/reports/1/value`. A list that exceeds the budget returns an error at
`/reports` or `/proposals`. Neither case returns a partial result.

If the raw value is one of the profile's `invalid_values`, `normalized_value` is
`%{"type" => "null"}` and `quality` is `"invalid"`. If the device sent no timestamp, `source_time` stays `nil`; the package does
not fill it in from the time you received the value.

## Exact numbers

`Wotex.Profiles.Unit.convert/4` converts between units of the same quantity without
rounding. If the exact answer needs repeating decimals, or more digits than your
limits allow, you get an error instead of an approximation.

## Identities

Every definition, binding and profile has a SHA-256 identity, calculated from its
meaning. Changing a note leaves it the same; changing a register number does not.
A reference is only a name with this hash. The package never downloads one or uses
it to choose code.

`Definition.parse/2` and `Profile.parse/2` also record a hash of the original bytes.
Values built from maps with `new/2` have no original bytes, so that hash is `nil`.

## Check profiles in CI

```console
mix wotex.profiles.finalize --contract contract.json --candidate draft.json --output bundle.json
mix wotex.profiles.validate --contract contract.json --candidate bundle.json
```

`finalize` fills in the hashes of a draft, and `validate` checks the result. Create
`contract.json` with `Wotex.Profiles.Contract.export/4`; it lists the bindings and
limits that your application supports. Keep the draft as your source file.

| Exit code | Meaning |
| --- | --- |
| 0 | The profile is compatible |
| 1 | The profile is not valid |
| 2 | The command could not run: bad arguments, contract or file access |

## Development

Run commands from the repository root:

```console
mix pkg wotex-profiles test test/wotex/profiles_test.exs
mix check.fast --package wotex-profiles
mix pkg wotex-profiles check --no-retry
```

The [profile language](../../docs/packages/wotex-profiles/specs/WPF.01-external-profile-language.md)
specification defines every field, and the
[completion contract](../../docs/packages/wotex-profiles/plans/wotex-profiles-completion.md)
lists the package's obligations.

## License

Wotex Profiles is released under the
[Apache License 2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex-profiles/LICENSE).
