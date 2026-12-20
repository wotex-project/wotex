defmodule Wotex.BLE.Check.Provisioned.Host do
  @moduledoc false

  alias Wotex.Workspace.NativeArtifact.{CanonicalJSON, Identity}

  @root Path.expand("../../../..", __DIR__)
  @lock Path.join(__DIR__, "linux.json")
  @dbus "sources/libdbus/dbus-1.16.6"
  @maximum 16_777_216

  @spec inputs!() :: map()
  def inputs! do
    {:unix, :linux} = :os.type()
    ~c"aarch64-unknown-linux-gnu" = :erlang.system_info(:system_architecture)
    %{"schema" => "wotex.ble-linux-inputs@1", "system" => system} = lock = json!(@lock)
    true = System.version() == lock["elixir"]
    otp = Path.join([:code.root_dir(), "releases", System.otp_release(), "OTP_VERSION"])
    true = String.trim(File.read!(otp)) == lock["otp"]
    true = File.read!("/etc/os-release") =~ ~s(VERSION_ID="24.04")
    true = digest!("/usr/bin/tar") == lock["tar_sha256"]

    for {_, tool} <- lock["tools"] do
      %{"path" => path, "sha256" => sha} = tool
      ^sha = Identity.sha256(File.read!(path))
    end

    for {path, expected} <- system["files"] do
      verify_file!(path, expected)
    end

    for {path, target} <- system["links"] do
      %{type: :symlink, uid: 0, gid: 0} = File.lstat!(path)
      ^target = File.read_link!(path)
    end

    {:error, :enoent} = File.lstat("/etc/ld.so.preload")

    for {package, entry} <- system["packages"] do
      {version, 0} =
        System.cmd("/usr/bin/dpkg-query", ["-W", "-f=${Version}", package], env: environment())

      true = entry["version"] == version
      true = digest!("/usr/share/doc/#{package}/copyright") == entry["copyright"]
    end

    lock
  end

  @spec environment() :: [{String.t(), String.t() | nil}]
  def environment do
    System.get_env()
    |> Map.new(fn {key, _} -> {key, nil} end)
    |> Map.merge(%{
      "HOME" => "/root",
      "HEX_HOME" => "/checked/hex",
      "HEX_OFFLINE" => "1",
      "ERL_FLAGS" => "+S 4:4",
      "WOTEX_PATH_DEPS" => "1",
      "MIX_ENV" => "dev",
      "PATH" => "/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin",
      "LC_ALL" => "C.UTF-8"
    })
    |> Map.to_list()
  end

  @spec stage_system!(Path.t(), map()) :: Path.t()
  def stage_system!(work, system) do
    root = Path.join(work, "system")
    File.mkdir!(root)

    for {path, expected} <- system["files"], path != "/etc/ld.so.cache" do
      file = Path.join(root, String.trim_leading(path, "/"))
      File.mkdir_p!(Path.dirname(file))
      File.cp!(path, file)
      verify_file!(file, expected)
    end

    for {path, target} <- system["links"] do
      File.ln_s!(target, Path.join(root, String.trim_leading(path, "/")))
    end

    root
  end

  @spec notices!(Path.t(), map()) :: map()
  def notices!(native, lock) do
    dbus = Path.join(native, @dbus)
    own = ~w(LICENSE NOTICE priv/bluez/native/vendor/LICENSE.MIT)
    texts = Path.wildcard(Path.join(dbus, "LICENSES/*.txt")) |> Enum.sort()
    true = length(texts) in 1..64

    files =
      Enum.map(own, &{"wotex-ble/" <> &1, Path.join(@root, &1)}) ++
        Enum.map(
          [Path.join(dbus, "COPYING") | texts],
          &{"libdbus/" <> Path.relative_to(&1, dbus), &1}
        ) ++
        Enum.map(
          Map.keys(lock["system"]["packages"]),
          &{"ubuntu/#{&1}/copyright", "/usr/share/doc/#{&1}/copyright"}
        ) ++
        Enum.map(
          ~w(Apache-2.0 GPL-2 GPL-3 LGPL-2.1 LGPL-3),
          &{"common/" <> &1, "/usr/share/common-licenses/" <> &1}
        )

    Map.new(files, fn {name, path} ->
      bytes = read!(path, 1_048_576)
      {name, %{"sha256" => Identity.sha256(bytes), "bytes_base64" => Base.encode64(bytes)}}
    end)
  end

  @spec json!(Path.t()) :: map()
  def json!(file) do
    {map, nil, ""} =
      JSON.decode(read!(file, 1_048_576), nil,
        object_finish: fn fields, parent ->
          object = Map.new(fields)
          true = length(fields) == map_size(object)
          {object, parent}
        end
      )

    true = is_map(map)
    map
  end

  @spec write!(Path.t(), map()) :: String.t()
  def write!(path, record) do
    bytes = CanonicalJSON.encode!(record)
    true = byte_size(bytes) <= @maximum
    File.write!(path, bytes, [:binary, :exclusive])
    File.chmod!(path, 0o644)
    Identity.sha256(bytes)
  end

  @spec digest!(Path.t()) :: String.t()
  def digest!(file), do: Identity.sha256(read!(file, @maximum))

  @spec check_directory!(Path.t()) :: :ok
  def check_directory!("/"), do: :ok

  def check_directory!(path) do
    :absolute = Path.type(path)
    ^path = Path.expand(path)
    %{type: :directory} = File.lstat!(path)
    check_directory!(Path.dirname(path))
  end

  defp verify_file!(path, expected) do
    %{type: :regular, uid: 0, gid: 0, size: size, mode: mode} = File.lstat!(path)
    true = expected["mode"] == Bitwise.band(mode, 0o7777)
    true = expected["size"] == size
    true = expected["sha256"] == digest!(path)
  end

  defp read!(file, maximum) do
    %{type: :regular, size: size} = before = File.lstat!(file)
    true = size in 1..maximum
    bytes = File.read!(file)
    ^size = byte_size(bytes)
    after_read = File.lstat!(file)
    true = %{after_read | atime: before.atime} == before
    bytes
  end
end
