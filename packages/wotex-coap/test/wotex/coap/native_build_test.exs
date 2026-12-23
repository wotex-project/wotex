defmodule Wotex.CoAP.NativeBuildTest do
  @moduledoc false

  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Wotex.Coap.Native.Build, as: BuildTask
  alias Wotex.CoAP.{Native.Build, Native.BuildOperations, Native.Workspace, NativeBackend}
  alias Wotex.CoAP.TestBuildOperations, as: Operations

  @revision "2dae53cede20d30fda9a243b7ebc4472ee1871bf"

  defmodule TaskBuild do
    @moduledoc false

    @spec run(String.t()) :: {:ok, map()} | {:error, term()}
    def run(_), do: Process.get({__MODULE__, :result})

    @spec result(term()) :: term()
    def result(value), do: Process.put({__MODULE__, :result}, value)

    @spec reset() :: term()
    def reset, do: Process.delete({__MODULE__, :result})
  end

  setup do
    Operations.reset()
    TaskBuild.reset()

    root =
      Path.join(System.tmp_dir!(), "wotex-coap-native-build-#{System.unique_integer([:positive])}")

    on_exit(fn ->
      Operations.reset()
      TaskBuild.reset()
      File.rm_rf!(root)
    end)

    %{root: root}
  end

  test "WCO-N01 accepts exactly one absolute workspace before build I/O" do
    assert {:ok, "/absolute/workspace"} = Build.arguments(["--workspace", "/absolute/workspace"])

    for invalid <- [
          nil,
          [],
          ["--workspace"],
          ["--workspace", "relative"],
          ["--workspace", nil],
          ["--workspace", "/one", "--workspace", "/two"],
          ["--unknown", "/one"],
          ["--workspace", "/one/../two"],
          ["--workspace", "/one\nother"],
          ["--workspace", "/one" <> <<0>>]
        ] do
      assert {:error, :invalid_native_build_arguments} = Build.arguments(invalid)
    end

    assert {:error, :invalid_build_workspace} = Build.run(nil, Operations)
    assert {:error, :invalid_build_workspace} = Build.run_resolved(nil, %{}, Operations)
    assert length(Build.artifacts()) == 25
    assert_raise Mix.Error, ~r/usage:/, fn -> BuildTask.run(["--workspace", "relative"]) end
    assert Mix.Project.config()[:aliases][:"wotex.native.build"] == "wotex.coap.native.build"
  end

  test "WCO-N01 builds a complete content-bound manifest and verifies reuse", %{root: root} do
    assert {:ok, %{reused: false, manifest: manifest}} = Build.run(root, Operations)
    assert manifest["schema"] == "wotex.coap.native@1"

    assert manifest["backend"] == %{
             "name" => "libcoap",
             "version" => "4.3.5b",
             "revision" => @revision
           }

    assert manifest["build"]["feature_probe"]["oscore"]
    assert manifest["build"]["worker_probe"]["event"] == "ready"
    assert length(manifest["build"]["steps"]) == 20
    assert manifest["build"]["sanitizers"] == []
    assert length(manifest["build"]["dynamic_dependencies"]) == 1
    patches = manifest["build"]["source"]["patches"]
    assert length(patches) == 10
    assert List.last(patches)["path"] == "patches/0011-avoid-pending-response-id.patch"
    assert "logs/patch-10.log" in Build.artifacts()
    assert map_size(manifest["build"]["tools"]["versions"]) == 7

    executable = Path.join(root, "bin/wotex-coap-oscore")
    manifest_path = Path.join(root, "native-manifest.json")
    assert {:ok, backend} = NativeBackend.verify(%{executable: executable, manifest: manifest_path})
    assert backend.sha256 == manifest["executables"]["wotex-coap-oscore"]["sha256"]
    refute File.exists?(Path.join(root, "sources"))
    refute File.exists?(Path.join(root, "build"))
    refute File.exists?(Path.join(root, "probe"))

    original = File.read!(manifest_path)
    assert {:ok, %{reused: true, manifest: ^manifest}} = Build.run(root, Operations)
    assert File.read!(manifest_path) == original

    Operations.fail(:version_change)
    assert {:error, :build_manifest_mismatch} = Build.run(root, Operations)
    Operations.reset()

    log = Path.join(root, "logs/worker-probe.log")
    File.write!(log, "tampered")
    assert {:error, :build_manifest_mismatch} = Build.run(root, Operations)
    assert File.read!(log) == "tampered"
  end

  test "WCO-N01 command and semantic failures never publish readiness", %{root: root} do
    for mode <- [
          :bootstrap,
          :version,
          :download,
          :extract,
          :patched,
          :feature,
          :worker,
          :dependencies,
          :identify
        ] do
      workspace = Path.join(root, Atom.to_string(mode))
      Operations.fail(mode)
      assert {:error, _} = Build.run(workspace, Operations)
      refute File.exists?(Path.join(workspace, "native-manifest.json"))
      Operations.reset()
    end
  end

  test "WCO-N01 the default build entry rejects a non-path workspace before resolving tools" do
    assert {:error, :invalid_build_workspace} = Build.run(:workspace)
  end

  test "WCO-N01 unrelated workspace content remains untouched", %{root: root} do
    File.mkdir!(root)
    preserved = Path.join(root, "preserve")
    File.write!(preserved, "original")
    assert {:error, :unrecognized_build_workspace} = Build.run(root, Operations)
    assert File.read!(preserved) == "original"
    assert File.ls!(root) == ["preserve"]
  end

  test "WCO-N01 task reports completion, verified reuse and finite failure" do
    workspace = "/absolute/workspace"
    TaskBuild.result({:ok, %{reused: false}})

    assert capture_io(fn ->
             assert :ok = BuildTask.execute(["--workspace", workspace], TaskBuild)
           end) =~
             "Native build completed: #{workspace}"

    TaskBuild.result({:ok, %{reused: true}})

    output =
      capture_io(fn -> assert :ok = BuildTask.execute(["--workspace", workspace], TaskBuild) end)

    assert output =~ "Native build verified: #{workspace}"
    assert output =~ "Executable: #{workspace}/bin/wotex-coap-oscore"
    assert output =~ "Manifest: #{workspace}/native-manifest.json"

    TaskBuild.result({:error, :fixture_failure})

    assert_raise Mix.Error, ~r/CoAP native build failed: :fixture_failure/, fn ->
      BuildTask.execute(["--workspace", workspace], TaskBuild)
    end
  end

  test "WCO-N01 production operations delegate bounded tool, command, archive and digest work", %{
    root: root
  } do
    File.mkdir!(root)
    assert {:ok, tools} = BuildOperations.resolve()

    assert {:ok, identified} =
             BuildOperations.identify(tools.paths, tools.openssl_root, tools.target)

    assert identified.hashes == tools.hashes
    source = Path.join(root, "source.c")
    guardian = Path.join(root, "guardian")
    File.write!(source, "int main(void) { return 0; }\n")

    assert {:ok, %{exit_status: 0}} =
             BuildOperations.direct(
               tools.paths.cc,
               ["-std=c11", source, "-o", guardian],
               root,
               timeout: 10_000,
               output: 65_536,
               env: []
             )

    assert {:ok, digest} = BuildOperations.digest(guardian)
    assert digest =~ ~r/\A[0-9a-f]{64}\z/

    command_guardian = Path.join(root, "build-command")

    assert {:ok, %{exit_status: 0}} =
             BuildOperations.direct(
               tools.paths.cc,
               [
                 "-std=c11",
                 Path.expand("native/oscore/build_command.c"),
                 "-o",
                 command_guardian
               ],
               root,
               timeout: 10_000,
               output: 65_536,
               env: []
             )

    assert {:ok, %{exit_status: 0}} =
             BuildOperations.command(command_guardian, guardian, [], root,
               timeout: 10_000,
               output: 65_536,
               cleanup: 1_000,
               env: []
             )

    archive = Path.join(root, "source.tar.gz")

    :ok =
      :erl_tar.create(String.to_charlist(archive), [{~c"source/value", "content"}], [:compressed])

    destination = Path.join(root, "extracted")

    assert :ok =
             BuildOperations.extract(archive, destination, %{
               root: "source",
               sha256: Base.encode16(:crypto.hash(:sha256, File.read!(archive)), case: :lower)
             })

    assert File.read!(Path.join(destination, "source/value")) == "content"
  end
end
