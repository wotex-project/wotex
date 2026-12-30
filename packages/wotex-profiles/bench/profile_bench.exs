Code.require_file("../test/support/fixtures.ex", __DIR__)

alias Wotex.Profiles.{Compiler, Error, Interpreter, Profile}
alias Wotex.Profiles.Test.Fixtures

limits = Fixtures.limits()
bytes = Fixtures.bytes("compiler-profile")
profile = Fixtures.json("compiler-profile")
capture = Fixtures.json("capture")

closure = Fixtures.closure()
{:ok, projection} = Compiler.compile(profile, closure, capture, limits)
report = Fixtures.report(projection)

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
