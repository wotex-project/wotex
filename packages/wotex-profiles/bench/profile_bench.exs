Code.require_file("../test/support/fixtures.ex", __DIR__)

alias Wotex.Profiles.{Compiler, Error, Interpreter, Profile}
alias Wotex.Profiles.Test.Fixtures

limits = Fixtures.limits()
bytes = Fixtures.bytes("compiler-profile")
profile = Fixtures.json("compiler-profile")
capture = Fixtures.json("capture")

closure = %{
  "definitions" => [Fixtures.definition()],
  "bindings" => [Fixtures.json("installed-binding")],
  "contracts" => Fixtures.json("installed-contracts")
}

{:ok, projection} = Compiler.compile(profile, closure, capture, limits)

report = %{
  "channel_id" => "sample",
  "profile_sha256" => projection.data["profile_sha256"],
  "binding" => projection.data["binding"],
  "capture_epoch" => projection.data["capture_epoch"],
  "source_ref" => "synthetic-source",
  "source_epoch" => String.duplicate("e", 32),
  "sequence" => nil,
  "source_time" => nil,
  "receipt_time" => %{"epoch" => String.duplicate("f", 32), "monotonic_us" => "1"},
  "continuity" => "baseline",
  "quality" => "usable",
  "quality_reason" => nil,
  "value" => %{"type" => "sint", "value" => "25"}
}

sentinel = put_in(report, ["value", "value"], "-1")
stale = %{report | "capture_epoch" => String.duplicate("a", 32)}
expected = report["value"]

Benchee.run(
  %{
    "parse profile" => fn -> {:ok, _} = Profile.parse(bytes, limits) end,
    "compile with capture" => fn ->
      {:ok, ^projection} = Compiler.compile(profile, closure, capture, limits)
    end,
    "interpret sample" => fn ->
      {:ok, %{"normalized_value" => ^expected, "quality" => "usable"}} =
        Interpreter.project(projection, report, limits)
    end,
    "interpret missing sentinel" => fn ->
      {:ok, %{"quality" => "invalid", "quality_reason" => "profile_sentinel"}} =
        Interpreter.project(projection, sentinel, limits)
    end,
    "refuse stale capture" => fn ->
      {:error, %Error{code: :stale_basis}} = Interpreter.project(projection, stale, limits)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/profile.md",
     title: "# Single-channel profile processing",
     description:
       "An offline profile with one installed binding. Inputs are loaded before timing. Each interpretation revalidates the compiled projection and one signed integer report."}
  ]
)
