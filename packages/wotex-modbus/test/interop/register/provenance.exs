defmodule Wotex.Modbus.Check.RegisterProvenance do
  @moduledoc false

  alias Wotex.Modbus.Check.RegisterInputs
  alias Wotex.Workspace.NativeArtifact.{CanonicalJSON, Identity}

  @system ~w(libc6-dev libgcc-13-dev libstdc++-13-dev binutils)
  @tools ~w(/usr/bin/gcc-13 /usr/bin/g++-13 /usr/bin/ld /usr/local/bin/rustc /usr/local/bin/cargo)
  @libraries ~w(libc.a libm.a libstdc++.a libgcc.a libgcc_eh.a)
  @rust "/usr/local/share/doc/rust"

  @spec write!(map(), map()) :: :ok
  def write!(input, identity) do
    legal = Path.join(input.work, "legal")
    File.mkdir!(legal)
    declarations!(input.sources, legal)
    runtime!(legal)

    components = %{
      "schema" => "wotex.register-components@1",
      "build_identity" => identity.identity,
      "package" => "wotex-modbus",
      "repository_revision" => identity.document["repository_revision"],
      "sources" => identity.document["first_party_source_sha256"],
      "rust" => String.trim(RegisterInputs.tool!(input, "/usr/local/bin/rustc", ["-Vv"])),
      "crates" => crates!(legal, input),
      "nlohmann-json" => %{"version" => "3.11.3", "sha256" => input.header, "license" => "MIT"},
      "system" => system!(input, legal),
      "toolchain" => input.lock,
      "libraries" => libraries!(input),
      "tools" => Map.new(@tools, &{Path.basename(&1), digest(&1)})
    }

    notices = Map.new(File.ls!(legal), &{&1, File.read!(Path.join(legal, &1))})
    write!(input.payload, "notices.json", notices)
    write!(input.payload, "components.json", components)

    write!(input.payload, "reference-build.json", %{
      "schema" => "wotex.register-static-reference@1",
      "build" => identity.document,
      "build_identity" => identity.identity,
      "components_sha256" => digest(Path.join(input.payload, "components.json")),
      "executables" =>
        Map.new(
          ~w(register-cpp register-custodian register-rust),
          &{&1, digest(Path.join(input.payload, &1))}
        )
    })
  end

  defp declarations!(package, legal) do
    for path <-
          ~w(LICENSE NOTICE test/native/register_codec_cpp/NOTICE
                   test/native/register_codec_cpp/vendor/LICENSE.MIT test/native/register_codec_rust/NOTICE) do
      copy!(Path.join(package, path), legal, String.replace(path, "/", "-"))
    end
  end

  defp runtime!(legal) do
    copy!(Path.join(@rust, "COPYRIGHT-library.html"), legal, "rust-stdlib.html")

    for name <- ~w(Apache-2.0 MIT LLVM-exception Unicode-3.0) do
      copy!(Path.join(@rust, "licenses/#{name}.txt"), legal, "rust-#{name}.txt")
    end

    for name <- ~w(GPL-3 LGPL-2.1 LGPL-3) do
      copy!("/usr/share/common-licenses/#{name}", legal, name)
    end
  end

  defp system!(input, legal) do
    Map.new(@system, fn package ->
      notice = copy!("/usr/share/doc/#{package}/copyright", legal, package <> "-copyright")

      [source, version] =
        input
        |> RegisterInputs.tool!("/usr/bin/dpkg-query", [
          "-W",
          "-f",
          "${source:Package} ${source:Version}",
          package
        ])
        |> String.split()

      ^version = Map.fetch!(input.lock["ubuntu_24_04"], source)
      {package, %{"source" => source, "version" => version, "notice" => notice}}
    end)
  end

  defp libraries!(input) do
    Map.new(@libraries, fn name ->
      path = RegisterInputs.tool!(input, "/usr/bin/g++-13", ["-print-file-name=#{name}"])
      path = String.trim(path)
      :absolute = Path.type(path)
      {name, digest(path)}
    end)
  end

  defp crates!(legal, input) do
    Map.new(input.packages, fn package ->
      name = package["name"]
      version = package["version"]
      key = name <> "-" <> version

      notices =
        package["manifest_path"]
        |> Path.dirname()
        |> Path.join("{LICENSE*,NOTICE*,COPYRIGHT*}")
        |> Path.wildcard()
        |> Enum.filter(&File.regular?/1)
        |> Enum.map(&copy!(&1, legal, key <> "-" <> Path.basename(&1)))

      true = notices != [] and is_binary(package["license"])

      {key,
       %{
         "name" => name,
         "version" => version,
         "archive_sha256" => Map.fetch!(input.crates, key),
         "license" => package["license"],
         "notices" => notices
       }}
    end)
  end

  defp copy!(src, dir, file) do
    dst = Path.join(dir, file)
    false = File.exists?(dst)
    File.cp!(src, dst)
    File.chmod!(dst, 0o644)
    true = File.stat!(dst).size > 0
    file
  end

  defp write!(root, name, data) do
    path = Path.join(root, name)
    File.write!(path, CanonicalJSON.encode!(data))
    File.chmod!(path, 0o644)
  end

  defp digest(path), do: Identity.sha256(File.read!(path))
end
