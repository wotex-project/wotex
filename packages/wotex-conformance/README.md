# Wotex Conformance

Test whether a library follows the W3C Web of Things standard, and get a report that
others can check.

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_conformance.svg)](https://hex.pm/packages/wotex_conformance)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_conformance)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_conformance.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-conformance/LICENSE)

The package has 24 test cases: 16 for Thing Descriptions 1.1 and 8 for Thing Models 1.1. It
runs your library in a separate program, compares the answers and writes a report. The
library can be in any language.

A good report means that these cases passed for this exact file. It is not a W3C
certificate, and 24 cases do not cover the whole standard.

## Installation

Wotex Conformance 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex_conformance, "~> 0.1"}
  ]
end
```

## 1. Write an adapter

The adapter is a small program between this package and your library. For each test case
it starts, reads one question as a line of JSON, writes one answer and stops.

This `adapter.exs` tests an Elixir library. It takes the compiled library from the archive
that is being tested, so the report is about that file:

```elixir
["--archive", archive] = System.argv()
{:ok, files} = :erl_tar.extract(String.to_charlist(archive), [:memory, :compressed])

for {path, beam} <- files, Path.extname(path) == ".beam" do
  module = String.to_atom(Path.basename(path, ".beam"))
  {:module, ^module} = :code.load_binary(module, path, beam)
end

%{"claim" => claim, "vector" => vector} = JSON.decode!(IO.binread(:line))
%{"document" => document, "projection" => pointers} = vector["input"]

find = fn pointer ->
  pointer
  |> String.split("/", trim: true)
  |> Enum.map(&String.replace(String.replace(&1, "~1", "/"), "~0", "~"))
  |> Enum.reduce_while({:ok, document}, fn
    key, {:ok, %{} = map} when is_map_key(map, key) -> {:cont, {:ok, map[key]}}
    key, {:ok, list} when is_list(list) -> {:cont, Enum.fetch(list, String.to_integer(key))}
    _key, _ -> {:halt, :error}
  end)
end

answer =
  if claim["operation"] in ["thing_description.parse", "thing_description.validate"] do
    actual =
      case MyLibrary.check(document) do
        :ok ->
          found = for pointer <- pointers, {:ok, value} <- [find.(pointer)], do: {pointer, value}
          %{"accepted" => true, "document" => Map.new(found)}

        {:error, errors} ->
          %{"accepted" => false, "errors" => Enum.sort_by(errors, &{&1["path"], &1["code"]})}
      end

    %{"outcome" => "observed", "actual" => actual, "codes" => []}
  else
    %{"outcome" => "unsupported", "codes" => ["operation_not_implemented"]}
  end

answer
|> Map.merge(%{
  "protocol" => "wotex.conformance.target",
  "protocol_version" => "1.0",
  "vector_id" => vector["id"]
})
|> JSON.encode!()
|> IO.binwrite()
```

Replace `MyLibrary.check/1` with a call to your own library. Each error is a map with
`code`, `phase` and `path`, such as
`%{"code" => "schema_violation", "phase" => "schema", "path" => "/title"}`.

If your library changes documents while reading them, look up the pointers in its result
instead of in `document`. Otherwise you test the input and not your library.

## 2. Run the test cases

```elixir
alias Wotex.Conformance
alias Wotex.Conformance.{Artifact, Report, Subject}
alias Wotex.Conformance.Target.External

archive = "/absolute/path/to/my_library.tar.gz"
{:ok, digest} = Artifact.digest_file(archive)

{:ok, subject} =
  Subject.from_map(%{
    id: "my-library",
    version: "1.2.3",
    artifact_digest: digest,
    interface: %{"kind" => "archive_adapter", "revision" => "1"}
  })

# Elixir needs to find Erlang and a few system tools.
path = Enum.join([Path.dirname(System.find_executable("erl")), "/usr/bin", "/bin"], ":")

{:ok, target} =
  External.from_map(%{
    executable: System.find_executable("elixir"),
    args: ["/absolute/path/to/adapter.exs", "--archive", "{subject_archive}"],
    artifact_path: archive,
    environment: %{"PATH" => path, "ELIXIR_ERL_OPTIONS" => "+fnu"}
  })

vectors = Application.app_dir(:wotex_conformance, "priv/vectors/thing-description-1.1")
{:ok, corpus} = Conformance.load_corpus(vectors)

{:ok, report} =
  Conformance.run(corpus, subject, target,
    generated_at: DateTime.utc_now(),
    environment: %{"runtime" => "otp-29"},
    select: {:ids, ["td11.parse.minimal", "td11.validate.missing-title"]}
  )
```

Leave out `select` to run all cases. Use `thing-model-1.1` for Thing Models.

The adapter gets only the environment variables that you list. A value can
have 1,024 bytes, which is often too little for your complete `PATH`. Do not put passwords
there.

## 3. Read the report

```elixir
for result <- report.results, result.status != :not_run do
  {result.vector_id, result.status, result.code}
end

{:ok, json} = Report.encode(report)
```

| Status | Meaning |
| --- | --- |
| `pass` | The answer was correct |
| `fail` | The answer was wrong |
| `unsupported` | The adapter said that the library cannot do this |
| `not_run` | You did not select this case |
| `infrastructure_error` | The test itself did not work: a timeout, a crash or an answer in the wrong form |

The report contains digests of the tested file, the test cases and the answers. It does
not contain the answers themselves. The adapter never sees the expected answer.

## Safety

The adapter is started directly, without a shell, with limits on time and output. It is
not a sandbox: your library can still use files and the network. Run a library that you do
not trust in a container.

## Development

Run commands from the repository root:

```console
mix pkg wotex-conformance test test/wotex/conformance/runner_test.exs
mix check.fast --package wotex-conformance
mix pkg wotex-conformance check --no-retry
```

The complete check also builds the package and tests it in a separate application.

| Read | For |
| --- | --- |
| [Specification](../../docs/packages/wotex-conformance/specs/WCF.01-conformance-runner.md) | Questions, answers, limits and errors |
| [What the cases cover](../../docs/packages/wotex-conformance/provenance/assertion-inventory.md) | Each case and the part of the standard |
| [Tested versions](../../docs/packages/wotex-conformance/provenance/runtime-compatibility.md) | Elixir and Erlang versions |
| [Package contents](../../docs/packages/wotex-conformance/provenance/package-inputs.md) | What is in the published package |

## License

[Apache-2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex-conformance/LICENSE)
