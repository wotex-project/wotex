defmodule InstalledBridge.Admission do
  @moduledoc false

  @controller "bin/wotex-matter-host"
  @peer "bin/chip-tool"
  @bridge "/obj/examples/wotex-matter-host/bin/wotex-matter-bridge-host"
  @material "/obj/examples/wotex-matter-host/bin/wotex-matter-sdk-bridge-bootstrap-test"
  @programs [
    @peer,
    @controller,
    @controller <> "-sanitized",
    "build-bridge" <> @bridge,
    "build-bridge" <> @material,
    "build-bridge-sanitized" <> @bridge,
    "build-bridge-sanitized" <> @material
  ]
  @anchors ~w(paa/Chip-Test-PAA-FFF1-Cert.der paa/Chip-Test-PAA-NoVID-Cert.der)
  @audits ~w(bridge_sdk_server_asan_ubsan bridge_sdk_server_normal
             bridge_sdk_storage_asan_ubsan bridge_sdk_storage_normal
             cmake_asan_ubsan cmake_normal osv)
  @root "/payload"

  @doc "Checks a separately approved projection of a software workspace, before any native launch."
  @spec verify!(String.t(), String.t(), String.t()) :: map()
  def verify!(revision, tree, pin) do
    nil = System.get_env("WOTEX_PATH_DEPS")
    {:unix, :linux} = :os.type()

    true =
      :erlang.system_info(:system_architecture) in [
        ~c"x86_64-pc-linux-gnu",
        ~c"x86_64-unknown-linux-gnu"
      ]

    true = Regex.match?(~r/\A[0-9a-f]{40}\z/, revision)
    true = Regex.match?(~r/\A[0-9a-f]{40}\z/, tree)
    read_only!(@root)
    inventory!(@root, @programs ++ @anchors ++ ~w(native-manifest.json workspace-manifest.json))

    %{
      "schema" => "wotex.matter.software-workspace@1",
      "status" => "ready",
      "mode" => "software",
      "target" => "x86_64-linux-gnu",
      "source_revision" => ^revision,
      "source_tree" => ^tree,
      "source_path" => "packages/wotex-matter",
      "sdk_revision" => "250a9e6c50ee2068107f3c4808b680f5f2925415",
      "sdk_archive_sha256" => "83032f0c98b02c8c16defc6e70ebe288c127ef3661153feca32839fb65b33628",
      "source" => %{"source_files_sha256" => inputs},
      "files" => files
    } = manifest!("workspace-manifest.json", pin)

    %{
      "schema" => "wotex.native-build",
      "version" => 1,
      "package" => "wotex_matter",
      "source_revision" => ^revision,
      "source_tree" => ^tree,
      "source_path" => "packages/wotex-matter",
      "source_files" => ^inputs,
      "audit_results" => audits
    } = manifest!("native-manifest.json", Map.fetch!(files, "native-manifest.json"))

    true = Enum.all?(@audits, &(Map.fetch!(audits, &1) == "passed"))

    for name <- @programs ++ @anchors do
      path = Path.join(@root, name)
      limit = if name in @programs, do: 1_073_741_824, else: 65_536

      verify_file!(
        path,
        Map.fetch!(files, name),
        limit,
        if(name in @programs, do: 0o555, else: 0o444)
      )
    end

    inputs
  end

  @doc "Selects the matching host and private test-material helper for one lane."
  @spec artifacts!(String.t()) :: map()
  def artifacts!(mode) when mode in ["normal", "sanitized"] do
    suffix = if mode == "sanitized", do: "-sanitized", else: ""

    %{
      host: Path.join(@root, @controller <> suffix),
      bridge_host: Path.join(@root, "build-bridge" <> suffix <> @bridge),
      bridge_material: Path.join(@root, "build-bridge" <> suffix <> @material),
      peer: Path.join(@root, @peer),
      paa: Path.join(@root, "paa")
    }
  end

  @spec digest(Path.t()) :: String.t()
  def digest(path) do
    path
    |> File.stream!(65_536)
    |> Enum.reduce(:crypto.hash_init(:sha256), fn chunk, state ->
      :crypto.hash_update(state, chunk)
    end)
    |> :crypto.hash_final()
    |> Base.encode16(case: :lower)
  end

  @doc "Requires a dedicated read-only mount with no nested mounts."
  @spec read_only!(Path.t()) :: :ok
  def read_only!(root) do
    mounts =
      for line <- File.stream!("/proc/self/mountinfo"),
          [_, _, _, _, mount, options | _] = String.split(line),
          mount == root or String.starts_with?(mount, root <> "/"),
          do: {mount, options}

    [{^root, options}] = mounts
    true = "ro" in String.split(options, ",")
    :ok
  end

  defp manifest!(name, pin) do
    path = Path.join(@root, name)
    verify_file!(path, pin, 1_048_576, 0o444)
    JSON.decode!(File.read!(path))
  end

  defp verify_file!(path, expected, limit, mode) do
    %{type: :regular, size: size, links: 1, mode: actual} = File.lstat!(path)
    true = size in 1..limit and Bitwise.band(actual, 0o7777) == mode
    ^expected = digest(path)
  end

  defp inventory!(root, files) do
    children = Enum.group_by(files, fn name -> hd(Path.split(name)) end)
    true = Enum.sort(File.ls!(root)) == Enum.sort(Map.keys(children))

    for {name, names} <- children, names != [name] do
      child = Path.join(root, name)
      %{type: :directory} = File.lstat!(child)
      inventory!(child, Enum.map(names, &Path.relative_to(&1, name)))
    end
  end
end
