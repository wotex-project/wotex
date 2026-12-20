defmodule Wotex.Modbus.Check.RegisterInputs do
  @moduledoc false

  alias Wotex.Workspace.NativeArtifact.{CanonicalJSON, Identity}

  @index "index.crates.io-1949cf8c6b5b557f"
  @source "registry+https://github.com/rust-lang/crates.io-index"
  @lock ~r/\Aname = "([a-z0-9_-]+)"\nversion = "([0-9.]+)"\nsource = "([^"]+)"\nchecksum = "([a-f0-9]{64})"\n/
  @root Path.expand("../../..", __DIR__)
  @rust Path.join(@root, "test/native/register_codec_rust")
  @cpp Path.join(@root, "test/native/register_codec_cpp")
  @native Path.join(@root, "test/interop/native")

  @spec prepare!(Path.t(), Path.t(), map()) :: map()
  def prepare!(work, cache, source) do
    lock = verify_tools!()
    File.mkdir!(work)
    File.chmod!(work, 0o700)
    cargo = Path.join(work, "cargo")
    input = %{work: work, cargo: cargo, sources: @root, payload: Path.join(work, "payload")}
    File.mkdir!(input.payload)
    expected = header!(source)
    crates = seed!(cache, cargo)
    "13.3.0" = tool!(input, "/usr/bin/g++-13", ["-dumpfullversion"]) |> String.trim()
    "rustc 1.97.1 " <> _ = tool!(input, "/usr/local/bin/rustc", ["--version"])

    packages =
      input
      |> cargo!("metadata", ["--format-version", "1"])
      |> JSON.decode!()
      |> Map.fetch!("packages")
      |> Enum.reject(&is_nil(&1["source"]))

    # Check what Cargo actually resolved, including build dependencies.
    true = length(packages) == map_size(crates)

    true =
      MapSet.new(packages, &(&1["name"] <> "-" <> &1["version"])) == MapSet.new(Map.keys(crates))

    for package <- packages do
      @source = package["source"]
      id = package["name"] <> "-" <> package["version"]
      expected_path = Path.join([cargo, "registry/src", @index, id, "Cargo.toml"])
      ^expected_path = Map.fetch!(package, "manifest_path")
    end

    Map.merge(input, %{crates: crates, packages: packages, header: expected, lock: lock})
  end

  @spec compile!(map()) :: :ok
  def compile!(input) do
    cpp = Path.join(input.payload, "register-cpp")
    rust = Path.join(input.payload, "register-rust")
    target = "aarch64-unknown-linux-gnu"
    target_dir = Path.join(input.work, "target")

    guard = Path.join(input.payload, "register-custodian")
    filter = Path.join(input.work, "register_filter.o")
    flags = ["-ffile-prefix-map=#{@root}=/src" | ~w(-std=c11 -O2 -Wall -Wextra -Werror)]

    tool!(
      input,
      "/usr/bin/gcc-13",
      flags ++ ["-static", "-s", Path.join(@native, "register_custodian.c"), "-o", guard]
    )

    tool!(
      input,
      "/usr/bin/gcc-13",
      flags ++ ["-c", "-fPIC", Path.join(@native, "register_filter.c"), "-o", filter]
    )

    tool!(input, "/usr/bin/g++-13", [
      "-std=c++17",
      "-Wall",
      "-Wextra",
      "-Werror",
      "-O2",
      "-static",
      "-s",
      "-ffile-prefix-map=#{@root}=/src",
      Path.join(@cpp, "main.cpp"),
      filter,
      "-o",
      cpp
    ])

    cargo!(input, "rustc", [
      "--release",
      "--target",
      target,
      "--target-dir",
      target_dir,
      "--",
      "-C",
      "link-arg=#{filter}",
      # rustc appends the object after its standard static libraries.
      "-C",
      "link-arg=/usr/lib/aarch64-linux-gnu/libc.a"
    ])

    File.cp!(Path.join([target_dir, target, "release/wotex-modbus-register-reference"]), rust)
    Enum.each([cpp, rust, guard], &File.chmod!(&1, 0o755))
  end

  @spec tool!(map(), String.t(), [String.t()]) :: binary()
  def tool!(input, command, args) do
    env =
      System.get_env()
      |> Map.new(fn {key, _} -> {key, nil} end)
      |> Map.merge(%{
        "PATH" => "/usr/local/bin:/usr/bin:/bin",
        "LANG" => "C",
        "HOME" => input.work,
        "SOURCE_DATE_EPOCH" => "0",
        "CARGO_HOME" => input.cargo,
        "CARGO_BUILD_JOBS" => "2",
        "CARGO_NET_OFFLINE" => "true",
        "CARGO_ENCODED_RUSTFLAGS" =>
          Enum.join(
            [
              "-Ctarget-feature=+crt-static",
              "--remap-path-prefix=#{input.work}=/build",
              "--remap-path-prefix=#{@root}=/src"
            ],
            <<31>>
          )
      })

    case System.cmd(command, args, cd: input.work, env: Map.to_list(env)) do
      {output, 0} -> output
      {_, status} -> raise "reference tool #{Path.basename(command)} exited with #{status}"
    end
  end

  defp cargo!(input, command, args) do
    manifest = Path.join(@rust, "Cargo.toml")

    tool!(input, "/usr/local/bin/cargo", [
      command,
      "--manifest-path",
      manifest,
      "--frozen",
      "--offline" | args
    ])
  end

  # Lock the installed sysroot as well as the image and upstream tool archives.
  # A version string alone cannot identify patched compilers or system headers.
  defp verify_tools! do
    lock = JSON.decode!(File.read!(Path.join(__DIR__, "linux.json")))

    %{"schema" => "wotex.register-linux-assembly-inputs@1", "usr_sha256" => files} = lock
    true = map_size(files) == 19

    for {relative, hash} <- files do
      path = Path.join("/usr", relative)
      ^hash = if File.dir?(path), do: tree_hash(path), else: file_hash(path)
    end

    lock
  end

  defp tree_hash(root) do
    root
    |> Path.join("**/*")
    |> Path.wildcard(match_dot: true)
    |> Enum.filter(&File.regular?/1)
    |> Map.new(&{Path.relative_to(&1, root), file_hash(&1)})
    |> CanonicalJSON.encode!()
    |> Identity.sha256()
  end

  defp file_hash(path), do: Identity.sha256(File.read!(path))

  defp header!(source) do
    %{"name" => "nlohmann-json", "revision" => "v3.11.3", "sha256" => hash} = source
    ^hash = Identity.sha256(File.read!(Path.join(@cpp, "vendor/json.hpp")))
    hash
  end

  # Never reuse unpacked crates or a contributor's Cargo configuration.
  defp seed!(cache, cargo) do
    root = Path.join("registry/index", @index)
    copy!(cache, cargo, Path.join(root, "config.json"))

    lock = File.read!(Path.join(@rust, "Cargo.lock"))
    [_ | packages] = String.split(lock, "[[package]]\n")

    {[_], dependencies} =
      Enum.split_with(
        packages,
        &String.starts_with?(&1, "name = \"wotex-modbus-register-reference\"\n")
      )

    checksums =
      for dependency <- dependencies, into: %{} do
        [_, name, version, @source, hash] = Regex.run(@lock, dependency)
        id = name <> "-" <> version
        path = Path.join(["registry/cache", @index, id <> ".crate"])
        ^hash = copy!(cache, cargo, path)
        copy!(cache, cargo, Path.join([root, ".cache", prefix(name), name]))
        {id, hash}
      end

    true = map_size(checksums) == length(dependencies) and dependencies != []
    checksums
  end

  defp prefix(<<a, b, c, d, _::binary>>), do: <<a, b, ?/, c, d>>
  defp prefix(<<a, _, _>>), do: <<?3, ?/, a>>
  defp prefix(name), do: Integer.to_string(byte_size(name))

  defp copy!(cache, cargo, relative) do
    src = Path.join(cache, relative)
    dst = Path.join(cargo, relative)
    %{type: :regular} = File.lstat!(src)
    File.mkdir_p!(Path.dirname(dst))
    File.cp!(src, dst)
    Identity.sha256(File.read!(dst))
  end
end
