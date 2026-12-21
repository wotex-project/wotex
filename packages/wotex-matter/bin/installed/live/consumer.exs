defmodule InstalledBridge.Consumer do
  @moduledoc false

  alias InstalledBridge.Admission

  @root "/consumer"
  @lib @root <> "/_build/prod/lib"
  @apps ~w(wotex wotex_runtime wotex_matter)a
  @packages ~w(decimal ex_json_schema installed_bridge jason telemetry wotex wotex_matter wotex_runtime)
  @tests ~w(test/interop/exposed_bridge_test.exs test/interop/exposed_bridge_commands_test.exs
            test/interop/exposed_bridge_conflict_test.exs)
  @helper "test/support/software/exposed_bridge.exs"
  @inputs [@helper, "test/support/software/controller_port.exs" | @tests]
  @matter @root <> "/packages/wotex_matter"

  @doc "Measures the locked production code and the five shipped test inputs before loading them."
  @spec identity!() :: String.t()
  def identity! do
    :ok = Admission.read_only!(@root)
    true = Enum.sort(File.ls!(@lib)) == @packages

    ebins =
      for name <- @packages,
          dir = ebin(name),
          entry <- File.ls!(dir) do
        true = Path.extname(entry) in [".app", ".beam"]
        Path.join(dir, entry)
      end

    files =
      [
        @root <> "/mix.lock",
        @root <> "/installation.json",
        @root <> "/mix.exs"
        | Enum.map(@inputs, &Path.join(@matter, &1))
      ] ++ ebins

    entries =
      for path <- Enum.sort(files) do
        %{type: :regular, links: 1} = File.lstat!(path)
        [path, 0, Admission.digest(path), 0]
      end

    :crypto.hash(:sha256, entries) |> Base.encode16(case: :lower)
  end

  @spec admit!(String.t()) :: map()
  def admit!(pin) do
    ^pin = identity!()
    data = JSON.decode!(File.read!(@root <> "/installation.json"))
    inputs = Admission.verify!(data["revision"], data["tree"], data["workspace"])
    true = Admission.digest(@root <> "/mix.lock") == Map.fetch!(inputs, "mix.lock")

    for name <- @inputs do
      true = Admission.digest(Path.join(@matter, name)) == Map.fetch!(inputs, name)
    end

    data
  end

  @doc "Requires every library module to come from this consumer's installed archives."
  @spec load!() :: map()
  def load! do
    for name <- @packages do
      true = Code.prepend_path(ebin(name))
    end

    counts =
      for app <- @apps, into: %{} do
        name = Atom.to_string(app)
        :ok = Application.load(app)
        [_ | _] = modules = Application.spec(app, :modules)
        directory = ebin(name)
        source = @root <> "/packages/" <> name <> "/lib/"

        for module <- modules do
          {:module, ^module} = Code.ensure_loaded(module)

          ^directory =
            module
            |> :code.which()
            |> List.to_string()
            |> Path.dirname()

          true = String.starts_with?(to_string(module.module_info(:compile)[:source]), source)
        end

        {name, length(modules)}
      end

    {:ok, _} = Application.ensure_all_started(:telemetry)
    passive!()
    counts
  end

  @spec passive!() :: :ok
  def passive! do
    started = Enum.map(Application.started_applications(), &elem(&1, 0))

    for app <- @apps do
      false = app in started
      true = Application.spec(app, :mod) in [nil, [], :undefined]
    end

    :ok
  end

  @doc "Runs a trusted suite against a pinned passive installation in a private Linux namespace."
  @spec run!(String.t(), String.t(), (-> map())) :: map()
  def run!(mode, pin, suite \\ &live_suite!/0) when mode in ["normal", "sanitized"] do
    :ok = Admission.read_only!("/harness")
    status = File.read!("/proc/self/status")
    true = Regex.match?(~r/^Uid:\s+65534\s+65534\s+65534\s+65534$/m, status)
    true = Regex.match?(~r/^CapEff:\s+0+$/m, status)
    true = Regex.match?(~r/^NoNewPrivs:\s+1$/m, status)
    nil = System.get_env("WOTEX_MATTER_EXPOSED_BRIDGE_FIXTURE")
    before = admit!(pin)
    modules = load!()
    retired!()

    started = System.monotonic_time(:millisecond)
    ExUnit.start(autorun: false, seed: 0, exclude: [:hardware])
    [{verified, _}] = Code.require_file(@helper, @matter)
    fixture = verified.fixture!(Admission.artifacts!(mode), "/run/bridge")
    System.put_env("WOTEX_MATTER_EXPOSED_BRIDGE_FIXTURE", fixture)
    result = suite.()
    ["fixture.json"] = File.ls!("/run/bridge")
    File.rm!(fixture)
    File.rmdir!("/run/bridge")
    elapsed = System.monotonic_time(:millisecond) - started
    retired!()
    :ok = passive!()
    ^before = admit!(pin)

    Map.merge(before, %{
      "mode" => mode,
      "modules" => modules,
      "identity" => pin,
      "elapsed_ms" => elapsed,
      "tests" => result.total,
      "remaining_native_processes" => 0
    })
  end

  defp live_suite! do
    Enum.each(@tests, &Code.require_file(&1, @matter))
    %{total: 8, failures: 0, skipped: 0, excluded: 0} = result = ExUnit.run()
    result
  end

  defp retired! do
    # This check runs in a private PID namespace. Also count zombie helpers
    # whose executable link has already disappeared.
    children =
      for path <- Path.wildcard("/proc/[0-9]*/comm"),
          {:ok, name} <- [File.read(path)],
          String.starts_with?(name, ["wotex-matter", "chip-tool", "node"]) do
        path
      end

    [] = children
  end

  defp ebin(name) do
    directory = Path.join(@lib, name)
    %{type: :directory} = File.lstat!(directory)
    path = Path.join(directory, "ebin")
    %{type: :directory} = File.lstat!(path)
    path
  end
end
