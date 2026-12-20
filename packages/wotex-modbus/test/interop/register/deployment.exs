defmodule Wotex.Modbus.Check.RegisterDeployment do
  @moduledoc false

  @root "/opt/register"
  @payload @root <> "/payload"
  @programs ~w(register-cpp register-custodian register-rust)
  @records ~w(components.json notices.json reference-build.json)
  @files @records ++ @programs
  @profile "register-codec-reference"
  @target "linux-aarch64"
  @digest ~r/\A[0-9a-f]{64}\z/

  @spec verify(term()) :: {:ok, map()} | {:error, :artifact_unverified}
  def verify(pin) do
    true = is_binary(pin) and Regex.match?(@digest, pin)
    :ok = isolation!()
    :ok = directory!("/opt")
    :ok = directory!(@root)
    :ok = directory!(@payload)
    ~w(assembly.json closure.json payload) = Enum.sort(File.ls!(@root))
    actual = Enum.sort(File.ls!(@payload))
    true = actual == ["artifact-manifest.json" | @files]

    approval = document!(@root, "assembly.json", pin)

    %{
      "schema" => "wotex.register-assembly@1",
      "profile" => @profile,
      "package" => "wotex-modbus",
      "target" => @target,
      "build_identity" => build,
      "payload_identity" => payload,
      "closure_sha256" => closure,
      "transport_sha256" => transport,
      "payload_manifest_sha256" => manifest
    } = approval

    true = Enum.all?([build, payload, closure, manifest, transport], &Regex.match?(@digest, &1))

    %{
      "schema" => "wotex.native-payload-manifest@1",
      "artifact_format" => "wotex.native-artifact@1",
      "profile" => @profile,
      "package" => "wotex-modbus",
      "target" => @target,
      "build_identity" => ^build,
      "payload_identity" => ^payload,
      "entries" => entries
    } = document!(@payload, "artifact-manifest.json", manifest)

    @files = Enum.map(entries, &Map.fetch!(&1, "path"))
    members = Map.new(entries, &member!/1)
    :ok = closure!(build, payload, closure, members)
    :ok = components!(approval, members)

    {:ok,
     %{
       pin: pin,
       assembly: approval,
       members: members,
       evidence: digest(["register-check-v1", 0, @root, 0, pin, 0, "ro:0:0:65532:nnp:no-caps"])
     }}
  rescue
    _ -> {:error, :artifact_unverified}
  end

  @spec open!(:cpp | :rust) :: port()
  def open!(language) when language in [:cpp, :rust] do
    empty = Enum.map(System.get_env(), fn {key, _} -> {String.to_charlist(key), false} end)

    Port.open({:spawn_executable, @payload <> "/register-custodian"}, [
      :binary,
      :exit_status,
      :use_stdio,
      packet: 4,
      cd: @payload,
      env: empty,
      args: [Atom.to_string(language)]
    ])
  end

  defp directory!(path) do
    %{type: :directory, uid: 0, gid: 0, mode: 0o40755} = File.lstat!(path)
    :ok
  end

  defp member!(entry) do
    %{
      "path" => name,
      "kind" => "file",
      "link_target" => nil,
      "mode" => mode,
      "size" => size,
      "sha256" => sha
    } = entry

    ^mode = if name in @programs, do: 0o755, else: 0o644
    bytes = read!(@payload, name, mode)
    ^size = byte_size(bytes)
    ^sha = digest(bytes)
    {name, sha}
  end

  defp read!(root, name, mode) do
    path = Path.join(root, name)
    expected = 0o100000 + mode
    %{type: :regular, uid: 0, gid: 0, links: 1, mode: ^expected, size: size} = File.lstat!(path)
    true = size in 1..4_194_304
    bytes = File.read!(path)
    ^size = byte_size(bytes)
    bytes
  end

  defp document!(root, name, sha) do
    data = read!(root, name, 0o644)
    ^sha = digest(data)
    JSON.decode!(data)
  end

  defp components!(approval, members) do
    build = approval["build_identity"]
    revision = approval["repository_revision"]
    components = members["components.json"]
    programs = Map.take(members, @programs)

    %{
      "schema" => "wotex.register-static-reference@1",
      "build_identity" => ^build,
      "executables" => ^programs,
      "components_sha256" => ^components,
      "build" => %{
        "descriptor_schema" => "wotex.native-artifact-descriptor@2",
        "repository_revision" => ^revision
      }
    } =
      document!(@payload, "reference-build.json", members["reference-build.json"])

    %{
      "schema" => "wotex.register-components@1",
      "build_identity" => ^build,
      "repository_revision" => ^revision
    } = document!(@payload, "components.json", components)

    :ok
  end

  defp closure!(build, payload, digest, members) do
    source = "wotex-modbus/#{@profile}/#{build}"

    %{
      "schema" => "wotex.native-dependency-closure@1",
      "result" => "passed",
      "target" => @target,
      "architecture" => "aarch64",
      "endianness" => "little",
      "system" => "host-linux",
      "system_identity" => "linux-host-native-v1",
      "artifacts" => [
        %{"name" => ^source, "build_identity" => ^build, "payload_identity" => ^payload}
      ],
      "edges" => [],
      "files" => files
    } = document!(@root, "closure.json", digest)

    @programs = Enum.map(files, &Map.fetch!(&1, "path"))

    for file <- files do
      %{
        "path" => path,
        "architecture" => "aarch64",
        "class" => "elf64",
        "endianness" => "little",
        "source" => ^source,
        "sha256" => hash,
        "interpreter" => nil,
        "needed" => [],
        "soname" => nil
      } = file

      ^hash = Map.fetch!(members, path)
    end

    :ok
  end

  defp isolation! do
    {:unix, :linux} = :os.type()
    ~c"aarch64-unknown-linux-gnu" = :erlang.system_info(:system_architecture)
    :ok = mounts!()
    status = File.read!("/proc/self/status") |> String.split("\n")

    for field <- ~w(Uid Gid) do
      true = "#{field}:\t65532\t65532\t65532\t65532" in status
    end

    for field <- ~w(CapInh CapPrm CapEff CapBnd CapAmb) do
      true = "#{field}:\t0000000000000000" in status
    end

    true = "NoNewPrivs:\t1" in status
    true = "Seccomp:\t2" in status
    :ok
  end

  # No nested or overlaid deployment mounts. The operator owns the immutable
  # backing store and private mount namespace for the duration of this check.
  defp mounts! do
    mounts =
      for line <- File.read!("/proc/self/mountinfo") |> String.split("\n", trim: true),
          [_, _, _, _, path, options | _] = String.split(line, " "),
          path in ["/", "/opt", @root] or String.starts_with?(path, @root <> "/") do
        true = "ro" in String.split(options, ",")
        path
      end

    ["/", @root] = Enum.sort(mounts)
    :ok
  end

  defp digest(data), do: :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)
end
