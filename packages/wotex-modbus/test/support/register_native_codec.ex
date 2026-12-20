defmodule Wotex.Modbus.RegisterNativeCodec do
  @moduledoc false

  alias Wotex.Modbus.RegisterCodec
  alias Wotex.Runtime.Codec.Wire

  @spec build!(Path.t()) :: map()
  def build!(workspace) do
    :absolute = Path.type(workspace)

    if File.exists?(workspace) and File.ls!(workspace) != [],
      do: raise("reference workspace must be empty")

    File.mkdir_p!(workspace)
    package = Path.expand("../..", __DIR__)
    native = Path.join(package, "test/native")
    cpp = Path.join(workspace, "register-cpp")
    rust_target = Path.join(workspace, "rust-target")
    cargo = Path.join(native, "register_codec_rust/Cargo.toml")

    run!("c++", [
      "-std=c++17",
      "-O2",
      "-Wall",
      "-Wextra",
      "-Werror",
      Path.join(native, "register_codec_cpp/main.cpp"),
      "-o",
      cpp
    ])

    run!("cargo", [
      "build",
      "--release",
      "--frozen",
      "--offline",
      "--manifest-path",
      cargo,
      "--target-dir",
      rust_target
    ])

    rust = Path.join(workspace, "register-rust")
    File.cp!(Path.join(rust_target, "release/wotex-modbus-register-reference"), rust)
    Enum.each([cpp, rust], &File.chmod!(&1, 0o755))
    {compiler, 0} = System.cmd("c++", ["--version"], env: environment())
    {rustc, 0} = System.cmd("rustc", ["--version"], env: environment())
    {commit, 0} = System.cmd("git", ["rev-parse", "HEAD"], cd: package, env: environment())
    commit = String.trim(commit)
    true = Regex.match?(~r/\A[0-9a-f]{40}\z/, commit)

    source_files =
      Path.wildcard(Path.join(native, "register_codec_{cpp,rust}/**/*"))
      |> Enum.filter(&File.regular?/1)
      |> Enum.sort()

    receipt = %{
      "schema" => "wotex.register-codec-reference-build@1",
      "repository_commit" => commit,
      "package_path" => "packages/wotex-modbus",
      "test_inputs" =>
        Map.new(
          ~w(test/support/register_native_codec.ex test/wotex/modbus/register_native_codec_test.exs
             test/support/register_transcript.ex test/support/register_codec_fixture.ex
             test/support/archive_exchange.exs test/support/archive_owner.exs
             bin/check_archive.exs bin/archive_inputs.exs
             test/support/register_process_fixture.ex test/support/register_process_driver.ex
             lib/wotex/modbus/register_codec.ex lib/wotex/modbus/register_codec/host.ex
             lib/wotex/modbus/register_codec/driver.ex lib/wotex/modbus/register_codec/host/configuration.ex
             lib/wotex/modbus/register_codec/host/control.ex lib/wotex/modbus/register_codec/host/slot.ex
             lib/wotex/modbus/register_codec/host/projection.ex
             mix.exs mix.lock
             test/test_helper.exs priv/fixtures/register_codec/contract.json
             priv/fixtures/register_codec/configuration.schema.json),
          &{&1, digest(Path.join(package, &1))}
        ),
      "runtime_modules" =>
        Map.new(
          [
            Wotex.Runtime.Codec,
            Wotex.Runtime.Codec.Call,
            Wotex.Runtime.Codec.Wire,
            Wotex.Runtime.Implementation.Admission,
            Wotex.Runtime.Implementation.Descriptor,
            Wotex.Runtime.Implementation.Plan
          ],
          &{Atom.to_string(&1), digest(:code.which(&1))}
        ),
      "contract" => RegisterCodec.contract(),
      "configuration_schema" => RegisterCodec.configuration_schema(),
      "target" => to_string(:erlang.system_info(:system_architecture)),
      "cpp_compiler" => hd(String.split(compiler, "\n")),
      "rust_compiler" => String.trim(rustc),
      "sources" => Map.new(source_files, &{Path.relative_to(&1, package), digest(&1)}),
      "executables" => %{"cpp" => digest(cpp), "rust" => digest(rust)},
      "classification" =>
        "functional reference build; no native enforcement or offline adoption qualification"
    }

    File.write!(
      Path.join(workspace, "reference-build.json"),
      Jason.encode!(receipt, pretty: true) <> "\n"
    )

    %{cpp: cpp, rust: rust, receipt: receipt}
  end

  # Run the existing package check in its own Mix process. The isolated
  # consumer has exited and returned its recorded bytes before playback.
  @spec installed!() :: {[[{binary(), binary() | nil}]], map()}
  def installed! do
    command = ~w(run --no-start --no-compile --no-deps-check bin/check_archive.exs --emit-exchange)

    # Mix may select a separate archive tree for every OTP release. Using
    # the home directory fallback here can load an incompatible Hex build.
    env =
      environment()
      |> Map.new()
      |> Map.merge(%{
        "MIX_ARCHIVES" => Mix.path_for(:archives),
        "HEX_NO_UPDATE_CHECK" => "1",
        "MIX_ENV" => "test",
        "WOTEX_PATH_DEPS" => "1"
      })
      |> Map.to_list()

    case System.cmd("mix", command,
           cd: Path.expand("../..", __DIR__),
           env: env,
           stderr_to_stdout: true
         ) do
      {output, 0} -> capture!(output)
      {_, status} -> raise "installed exchange failed with exit status #{status}"
    end
  end

  defp capture!(output) do
    [payload] = for "INSTALLED_EXCHANGE=" <> encoded <- String.split(output, "\n"), do: encoded
    {:ok, bytes} = Base.decode64(payload)

    %{"streams" => data, "modules" => modules, "archives" => archives, "lock_sha256" => lock} =
      receipt = JSON.decode!(bytes)

    true = map_size(receipt) == 4 and map_size(archives) == 3 and map_size(modules) == 3
    true = sha?(lock)

    for app <- [:wotex, :wotex_runtime, :wotex_modbus] do
      name = Atom.to_string(app)
      %{"files" => count, "sha256" => digest} = Map.fetch!(archives, name)
      true = is_integer(count) and count > 0 and sha?(digest)
      installed = Map.fetch!(modules, name)

      expected =
        app
        |> Application.spec(:modules)
        |> Enum.map(&Atom.to_string/1)
        |> Enum.sort()

      ^expected = Enum.sort(Map.keys(installed))
      true = expected != [] and Enum.all?(Map.values(installed), &sha?/1)
    end

    [7, 5] = Enum.map(data, &length/1)

    transcripts =
      Enum.map(data, fn pairs ->
        Enum.map(pairs, fn [request, reply] ->
          {:ok, _} = Wire.decode(request)
          if reply, do: {:ok, _} = Wire.decode(reply)
          {request, reply}
        end)
      end)

    {transcripts, Map.delete(receipt, "streams")}
  end

  defp sha?(value), do: is_binary(value) and String.match?(value, ~r/\A[0-9a-f]{64}\z/)

  defp run!(command, args) do
    case System.cmd(command, args, stderr_to_stdout: true, env: environment()) do
      {_, 0} -> :ok
      {output, _} -> raise "reference build failed: #{output}"
    end
  end

  defp environment do
    allowed =
      ~w(PATH HOME TMPDIR TMP TEMP CARGO_HOME RUSTUP_HOME RUSTUP_TOOLCHAIN SDKROOT DEVELOPER_DIR)

    Enum.map(System.get_env(), fn {key, value} ->
      {key, if(key in allowed, do: value, else: nil)}
    end)
  end

  defp digest(path), do: :crypto.hash(:sha256, File.read!(path)) |> Base.encode16(case: :lower)

  @spec start(Path.t()) :: port()
  def start(executable) do
    env = Enum.map(System.get_env(), fn {key, _} -> {String.to_charlist(key), false} end)

    Port.open({:spawn_executable, executable}, [
      :binary,
      :use_stdio,
      :exit_status,
      :stderr_to_stdout,
      :hide,
      {:args, []},
      {:env, env}
    ])
  end

  @spec send_bytes(port(), binary()) :: true
  def send_bytes(port, bytes), do: Port.command(port, bytes)

  @spec receive_frame(port()) :: {map(), binary()}
  def receive_frame(port) do
    {:ok, wire} = Wire.new(%{frame_bytes: 131_072, queue_bytes: 262_144})
    receive_frame(port, wire, <<>>)
  end

  defp receive_frame(port, wire, bytes) do
    receive do
      {^port, {:data, chunk}} ->
        case Wire.feed(wire, chunk) do
          {:ok, [], next} -> receive_frame(port, next, bytes <> chunk)
          {:ok, [frame], %{buffer: <<>>}} -> {frame, bytes <> chunk}
          other -> raise "unexpected reference frame: #{inspect(other)}"
        end

      {^port, {:exit_status, code}} ->
        raise "reference exited before reply: #{code}"
    after
      2000 -> raise "reference reply expired"
    end
  end

  @spec exit_status(port()) :: non_neg_integer()
  def exit_status(port) do
    receive do
      {^port, {:exit_status, code}} -> code
      {^port, {:data, _}} -> raise "unexpected reference output before exit"
    after
      2000 -> raise "reference exit expired"
    end
  end

  @spec close(port()) :: :ok
  def close(port) do
    if Port.info(port), do: Port.close(port)
    :ok
  end

  @spec collect(port()) :: {binary(), non_neg_integer()}
  def collect(port), do: collect(port, <<>>)

  defp collect(port, bytes) do
    receive do
      {^port, {:data, chunk}} when byte_size(bytes) + byte_size(chunk) <= 262_144 ->
        collect(port, bytes <> chunk)

      {^port, {:exit_status, code}} ->
        {bytes, code}
    after
      2000 -> raise "reference output/exit expired or exceeded its bound"
    end
  end
end
