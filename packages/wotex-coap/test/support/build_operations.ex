defmodule Wotex.CoAP.TestBuildOperations do
  @moduledoc false

  alias Wotex.CoAP.Native.Workspace

  @revision "2dae53cede20d30fda9a243b7ebc4472ee1871bf"

  @independent_peer_sha256 "0bf82d45791eeebbf9d781d0e66f47ddafe67ba36984a432771127f1ee6dd7d5"
  @patched %{
    "src/coap_oscore.c" => "6b1f5b64a04450316a34811280a7347d19c11dd8a056af1d73c17d51f400cec4",
    "src/oscore/oscore_cbor.c" =>
      "2632d708c38080e38e572d19ef5d57374c2f74bee04a3802af6fe6dc14cad98c",
    "src/coap_block.c" => "010c4ee6d6e385d6dc0716c8045c59126f91db711b1d86a76b57bce263c2b0b3",
    "src/coap_pdu.c" => "bb83c836e44ca410498513713922b88b1898bf1e85787b536b3fdf21fd02a200",
    "src/coap_net.c" => "207c60d345f2e0b4a1824f06048b3d8cc9126b39556cf235f85c13d73a3ed18f"
  }

  @spec resolve() :: {:ok, map()}
  def resolve do
    executable = System.find_executable("true")
    paths = Map.new(~w(cc cmake curl openssl patch pkg_config system)a, &{&1, executable})

    target =
      if Process.get({__MODULE__, :failure}) == :linux,
        do: {:linux, :x86_64},
        else: {:darwin, :aarch64}

    {:ok,
     %{
       paths: paths,
       hashes: hashes(paths),
       openssl_root: System.tmp_dir!(),
       target: target
     }}
  end

  @spec identify(map(), String.t(), term()) :: {:ok, map()} | {:error, atom()}
  def identify(paths, openssl_root, target) do
    if Process.get({__MODULE__, :failure}) == :identify,
      do: {:error, :changed_toolchain},
      else:
        {:ok, %{paths: paths, hashes: hashes(paths), openssl_root: openssl_root, target: target}}
  end

  @spec direct(term(), [String.t()], term(), term()) ::
          {:ok, map()} | {:error, atom(), map()}
  def direct(_, arguments, _, _) do
    if Process.get({__MODULE__, :failure}) == :bootstrap do
      {:error, :build_command_failed, %{output: "bootstrap failed", exit_status: 7}}
    else
      output = output(arguments)
      File.write!(output, "fixture guardian")
      File.chmod!(output, 0o700)
      {:ok, %{output: "compiled guardian\n", exit_status: 0}}
    end
  end

  @spec command(term(), String.t(), [String.t()], term(), term()) ::
          {:ok, map()} | {:error, atom(), map()}
  def command(_, executable, arguments, _, _) do
    mode = Process.get({__MODULE__, :failure})

    case command_kind(executable, arguments, mode) do
      :version_failure -> version_failure()
      :feature -> feature(mode)
      :worker_probe -> worker(mode)
      :peer_probe -> peer(mode)
      :fault_probe -> fault(mode)
      :runtime_probe -> success("")
      :download -> download(arguments, mode)
      :build -> build(arguments)
      :compile -> compile(arguments)
      :dependencies -> dependencies(mode)
      :version -> version(mode)
    end
  end

  @spec extract(term(), String.t(), map()) :: :ok | {:error, atom()}
  def extract(_, destination, %{root: root}) do
    if Process.get({__MODULE__, :failure}) == :extract do
      {:error, :fixture_extract_failed}
    else
      for file <- Map.keys(@patched) do
        path = Path.join([destination, root, file])
        File.mkdir_p!(Path.dirname(path))
        File.write!(path, "patched fixture")
      end

      File.mkdir_p!(Path.join([destination, root, "include"]))
      :ok
    end
  end

  @spec runtime(String.t()) :: {:ok, map()} | {:error, term()}
  def runtime(_) do
    if Process.get({__MODULE__, :failure}) == :runtime,
      do: {:error, :fixture_runtime_unavailable},
      else: {:ok, %{path: "/fixture/bin/java", sha256: String.duplicate("b", 64)}}
  end

  @spec digest(String.t()) :: {:ok, String.t()} | {:error, term()}
  def digest(path) do
    suffix =
      Enum.find(Map.keys(@patched), fn file ->
        String.ends_with?(path, "/" <> file)
      end)

    cond do
      String.ends_with?(path, "/bin/cf-plugtest-server.jar") ->
        if Process.get({__MODULE__, :failure}) == :independent_peer,
          do: {:ok, String.duplicate("c", 64)},
          else: {:ok, @independent_peer_sha256}

      Process.get({__MODULE__, :failure}) == :software_digest and
          String.ends_with?(path, "/lib/wotex/coap/software/build.ex") ->
        {:error, :fixture_digest_failed}

      suffix && Process.get({__MODULE__, :failure}) == :patched ->
        {:ok, String.duplicate("0", 64)}

      suffix ->
        {:ok, @patched[suffix]}

      true ->
        Workspace.digest(path)
    end
  end

  @spec fail(atom()) :: term()
  def fail(mode), do: Process.put({__MODULE__, :failure}, mode)

  @spec reset() :: term()
  def reset, do: Process.delete({__MODULE__, :failure})

  defp hashes(paths) do
    Map.new(paths, fn {key, path} ->
      {:ok, digest} = Workspace.digest(path)
      {key, digest}
    end)
  end

  defp success(output), do: {:ok, %{output: output, exit_status: 0}}
  defp output(arguments), do: argument_after(arguments, "-o")

  defp argument_after(arguments, option) do
    arguments
    |> Enum.drop_while(&(&1 != option))
    |> Enum.at(1)
  end

  defp download?(arguments), do: "--output" in arguments

  defp dynamic?(["-L", executable]), do: String.ends_with?(executable, "wotex-coap-oscore")
  defp dynamic?(_), do: false

  defp command_kind(_, ["--version"], :version), do: :version_failure
  defp command_kind(_, ["-version"], :runtime_probe), do: :runtime_probe

  defp command_kind(executable, arguments, _) do
    cond do
      String.ends_with?(executable, "native-feature-probe") -> :feature
      String.ends_with?(executable, "native-worker-probe") -> :worker_probe
      String.ends_with?(executable, "coap-server") -> :peer_probe
      String.contains?(executable, "/bin/faults/") -> :fault_probe
      download?(arguments) -> :download
      match?(["--build" | _], arguments) -> :build
      "-o" in arguments -> :compile
      dynamic?(arguments) -> :dependencies
      true -> :version
    end
  end

  defp version_failure,
    do: {:error, :build_command_failed, %{output: "version failed", exit_status: 7}}

  defp version(:version_change), do: success("changed tool version\n")
  defp version(_), do: success("fixture tool version\n")

  defp feature(:feature),
    do: success(~s({"backend":"libcoap","version":"wrong","oscore":false}\n))

  defp feature(_),
    do: success(~s({"backend":"libcoap","version":"libcoap 4.3.5","oscore":true}\n))

  defp worker(:worker), do: success(~s({"version":1,"event":"wrong"}\n))

  defp worker(_),
    do: success(~s({"version":1,"event":"ready","backend":"libcoap","revision":"#{@revision}"}\n))

  defp peer(:peer), do: success("unexpected software peer\n")

  defp peer(_) do
    {:error, :build_command_failed,
     %{
       output: "coap-server v4.3.5b\nDTLS and TLS support\n(Have OSCORE)\n",
       exit_status: 1
     }}
  end

  defp fault(:fault),
    do: {:error, :build_command_failed, %{output: "fault probe failed", exit_status: 9}}

  defp fault(_), do: success("software vector passed\n")

  defp download(_, :download),
    do: {:error, :build_command_failed, %{output: "download failed", exit_status: 22}}

  defp download(arguments, _) do
    File.write!(argument_after(arguments, "--output"), "fixture archive")
    success("downloaded\n")
  end

  defp build(arguments) do
    build = Enum.at(arguments, 1)
    File.mkdir_p!(build)

    if Path.basename(build) == "peer-build" do
      File.mkdir_p!(Path.join(build, "include"))
      File.write!(Path.join(build, "coap-server"), "fixture coap server")
      File.chmod!(Path.join(build, "coap-server"), 0o700)
      success("built software peer\n")
    else
      File.write!(Path.join(build, "libcoap-3.a"), "fixture static libcoap")
      success("built libcoap\n")
    end
  end

  defp compile(arguments) do
    output = output(arguments)
    File.mkdir_p!(Path.dirname(output))
    File.write!(output, "fixture executable #{Path.basename(output)}")
    File.chmod!(output, 0o700)
    success("compiled #{Path.basename(output)}\n")
  end

  defp dependencies(:dependencies), do: success("")
  defp dependencies(_), do: success("fixture => /usr/lib/fixture\n")
end
