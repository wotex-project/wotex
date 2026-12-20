defmodule Wotex.BLE.Check.Provisioned.Deployment do
  @moduledoc false

  alias Wotex.BLE.Check.Provisioned.Isolation

  @root "/opt/ble"
  @digest ~r/\A[0-9a-f]{64}\z/
  @programs ~w(output/bin/dbus-daemon output/bin/wotex-ble-guardian output/bin/wotex-ble-host)
  @native Enum.sort(["output/lib/libdbus-1.so.3" | @programs])
  @members Enum.sort(["components.json", "notices.json", "source-build.json" | @native])
  @multiarch "/usr/lib/aarch64-linux-gnu/"
  @system Enum.map(
            ~w(ld-linux-aarch64.so.1 libc.so.6 libexpat.so.1.9.1 libgcc_s.so.1 libm.so.6 libstdc++.so.6.0.33),
            &(@multiarch <> &1)
          )
  @links %{
    "/lib" => "usr/lib",
    "/usr/lib/ld-linux-aarch64.so.1" => "aarch64-linux-gnu/ld-linux-aarch64.so.1",
    (@multiarch <> "libexpat.so.1") => "libexpat.so.1.9.1",
    (@multiarch <> "libstdc++.so.6") => "libstdc++.so.6.0.33"
  }

  @spec verify(String.t()) :: {:ok, map()} | {:error, :artifact_unverified}
  def verify(pin) do
    true = is_binary(pin) and Regex.match?(@digest, pin)
    :ok = Isolation.check!()
    :ok = layout!()
    record = document!("assembly.json", pin)
    :ok = assembly!(record)
    members = members!(record)
    system = system!(record, members)
    :ok = closure!(record, members, system)

    {:ok,
     %{
       pin: pin,
       assembly: record,
       members: members,
       system: system,
       evidence: digest(["bluez-check-v1", 0, @root, 0, pin, 0, "ro:0:0:65534:nnp:no-caps"])
     }}
  rescue
    _ -> {:error, :artifact_unverified}
  end

  @spec digest(iodata()) :: String.t()
  def digest(bytes), do: :crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)

  defp layout! do
    layout = [
      {"",
       ~w(artifact-manifest.json assembly.json closure.json components.json notices.json output source-build.json)},
      {"output", ~w(bin lib)},
      {"output/bin", ~w(dbus-daemon wotex-ble-guardian wotex-ble-host)},
      {"output/lib", ["libdbus-1.so.3"]}
    ]

    for {dir, expected} <- layout do
      path = Path.join(@root, dir)
      %{type: :directory, uid: 0, gid: 0, mode: 0o40755} = File.lstat!(path)
      ^expected = Enum.sort(File.ls!(path))
    end

    :ok
  end

  defp assembly!(record) do
    %{
      "schema" => "wotex.ble-assembly@1",
      "profile" => "production",
      "package" => "wotex-ble",
      "target" => "linux-aarch64",
      "repository_revision" => revision
    } = record

    11 = map_size(record)
    true = Regex.match?(~r/\A[0-9a-f]{40}\z/, revision)

    for name <- ~w(build_identity payload_identity closure_sha256 payload_manifest_sha256
                    native_manifest_sha256 transport_sha256) do
      true = Regex.match?(@digest, Map.fetch!(record, name))
    end

    :ok
  end

  defp members!(record) do
    build = record["build_identity"]
    payload = record["payload_identity"]

    %{
      "schema" => "wotex.native-payload-manifest@1",
      "artifact_format" => "wotex.native-artifact@1",
      "profile" => "production",
      "package" => "wotex-ble",
      "target" => "linux-aarch64",
      "build_identity" => ^build,
      "payload_identity" => ^payload,
      "entries" => entries
    } = document!("artifact-manifest.json", record["payload_manifest_sha256"])

    @members = Enum.map(entries, &Map.fetch!(&1, "path"))

    Map.new(entries, fn entry ->
      %{
        "path" => name,
        "kind" => "file",
        "link_target" => nil,
        "mode" => mode,
        "size" => size,
        "sha256" => sha
      } = entry

      ^mode = if name in @programs, do: 0o755, else: 0o644
      bytes = read!(Path.join(@root, name), mode)
      ^size = byte_size(bytes)
      ^sha = digest(bytes)
      {name, sha}
    end)
  end

  defp read!(path, mode) do
    actual = 0o100000 + mode
    %{type: :regular, uid: 0, gid: 0, links: 1, mode: ^actual, size: size} = File.lstat!(path)
    true = size in 1..16_777_216
    bytes = File.read!(path)
    ^size = byte_size(bytes)
    bytes
  end

  defp document!(name, sha) do
    data = read!(Path.join(@root, name), 0o644)
    ^sha = digest(data)

    {map, nil, ""} =
      JSON.decode(data, nil,
        object_finish: fn fields, parent ->
          value = Map.new(fields)
          true = length(fields) == map_size(value)
          {value, parent}
        end
      )

    true = is_map(map)
    map
  end

  defp system!(record, members) do
    native = record["native_manifest_sha256"]
    build = record["build_identity"]

    %{
      "schema" => "wotex.ble-source-build@1",
      "build_identity" => ^build,
      "manifest_sha256" => ^native,
      "inputs" => %{
        "schema" => "wotex.ble-linux-inputs@1",
        "elixir" => version,
        "otp" => otp,
        "system" => %{"files" => files, "links" => links, "packages" => packages}
      }
    } =
      document!("source-build.json", members["source-build.json"])

    true = links == @links
    ^version = System.version()
    otp_path = Path.join([:code.root_dir(), "releases", System.otp_release(), "OTP_VERSION"])
    ^otp = String.trim(File.read!(otp_path))
    revision = record["repository_revision"]
    notices = members["notices.json"]

    %{
      "schema" => "wotex.ble-components@1",
      "package" => "wotex-ble",
      "revision" => ^revision,
      "system" => ^packages,
      "notices_sha256" => ^notices
    } =
      document!("components.json", members["components.json"])

    true = Enum.sort(Map.keys(files)) == ["/etc/ld.so.cache" | @system]

    for {name, target} <- @links do
      %{type: :symlink, uid: 0, gid: 0} = File.lstat!(name)
      ^target = File.read_link!(name)
    end

    Map.new(files, fn {name, %{"mode" => mode, "size" => size, "sha256" => sha}} ->
      0 = Bitwise.band(mode, 0o022)
      bytes = read!(name, mode)
      ^size = byte_size(bytes)
      ^sha = digest(bytes)
      {name, sha}
    end)
  end

  defp closure!(record, members, system) do
    build = record["build_identity"]
    payload = record["payload_identity"]
    source = "wotex-ble/production/" <> build

    %{
      "schema" => "wotex.native-dependency-closure@1",
      "result" => "passed",
      "target" => "linux-aarch64",
      "architecture" => "aarch64",
      "endianness" => "little",
      "system" => "host-linux",
      "system_identity" => "linux-host-native-v1",
      "artifacts" => [
        %{"name" => ^source, "build_identity" => ^build, "payload_identity" => ^payload}
      ],
      "edges" => edges,
      "files" => files
    } = document!("closure.json", record["closure_sha256"])

    native = Enum.map(@native, &{source, &1, members[&1]})
    root = Enum.map(@system, &{"rootfs", String.trim_leading(&1, "/"), system[&1]})
    expected = root ++ native
    ^expected = Enum.map(files, &{&1["source"], &1["path"], &1["sha256"]})
    index = Map.new(files, &{&1["id"], &1["sha256"]})
    10 = map_size(index)
    28 = length(edges)

    for edge <- edges do
      true = Map.has_key?(index, edge["from"])
      true = Map.fetch!(index, edge["provider"]) == edge["provider_digest"]
    end

    :ok
  end
end
