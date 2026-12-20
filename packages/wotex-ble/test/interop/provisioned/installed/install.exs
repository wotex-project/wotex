defmodule Wotex.BLE.Check.Provisioned.Install do
  @moduledoc false

  @outer ~w(CHECKSUM VERSION contents.tar.gz metadata.config)
  @versions ~w(wotex wotex_runtime wotex_ble)
  @sha ~r/\A[0-9a-f]{64}\z/

  @spec run([String.t()]) :: :ok
  def run(["--pins", core, runtime, ble, lock]) do
    {:unix, :linux} = :os.type()
    "/consumer" = File.cwd!()
    [] = File.ls!(".")
    nil = System.get_env("WOTEX_PATH_DEPS")
    "1" = System.fetch_env!("HEX_OFFLINE")
    "prod" = System.fetch_env!("MIX_ENV")
    pins = Enum.zip(@versions, [core, runtime, ble])
    lock_bytes = pinned!("mix.lock", lock, 16_384)

    for {app, pin} <- pins do
      archive = pinned!(app <> ".tar", pin, 16_777_216)
      install!(archive, app)
    end

    File.write!("mix.exs", project(), [:exclusive])
    File.write!("mix.lock", lock_bytes, [:exclusive])
    started = System.monotonic_time(:millisecond)
    run_mix!(["deps.get", "--check-locked"])
    run_mix!(["compile", "--warnings-as-errors"])
    ^lock_bytes = File.read!("mix.lock")
    archives = Map.new(pins)
    File.write!("archives.json", JSON.encode!(archives), [:exclusive])
    elapsed = System.monotonic_time(:millisecond) - started
    IO.write(["installed three pinned archives in #{elapsed} ms with lock ", lock, "\n"])
    :ok
  end

  defp pinned!(name, sha, max) do
    true = Regex.match?(@sha, sha)
    file = Path.join("/candidates", name)
    %{type: :regular, size: size} = File.lstat!(file)
    true = size in 1..max
    bytes = File.read!(file)
    ^size = byte_size(bytes)
    ^sha = :crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)
    bytes
  end

  defp install!(archive, app) do
    outer = files!(archive, [])
    @outer = Enum.sort(Map.keys(outer))
    "3" = outer["VERSION"]
    members = files!(Map.fetch!(outer, "contents.tar.gz"), [:compressed])
    true = Map.has_key?(members, "mix.exs")
    true = Enum.any?(Map.keys(members), &String.starts_with?(&1, "lib/"))

    for {name, bytes} <- members do
      target = Path.join(["extracted", app, name])
      File.mkdir_p!(Path.dirname(target))
      File.write!(target, bytes, [:binary, :exclusive])
    end
  end

  # Only inspect archives whose complete bytes matched an independent pin.
  # Never ask the tar library to create paths or follow links.
  defp files!(bytes, options) do
    {:ok, table} = :erl_tar.table({:binary, bytes}, [:verbose | options])

    total =
      Enum.reduce(table, 0, fn {name, :regular, size, _, _, _, _}, sum ->
        safe!(to_string(name))
        true = size in 0..16_777_216
        sum + size
      end)

    true = total <= 33_554_432 and length(table) in 1..4096

    {:ok, data} = :erl_tar.extract({:binary, bytes}, [:memory | options])
    entries = Map.new(data, fn {name, contents} -> {safe!(to_string(name)), contents} end)
    true = length(table) == map_size(entries) and length(table) == length(data)

    for {name, :regular, size, _, _, _, _} <- table do
      ^size = byte_size(Map.fetch!(entries, to_string(name)))
    end

    entries
  end

  defp safe!(name) do
    true = byte_size(name) in 1..512
    false = String.contains?(name, ["\\", <<0>>])
    false = Enum.any?(String.split(name, "/"), &(&1 in ["", ".", ".."]))
    name
  end

  defp project do
    """
    defmodule BlueZConsumer.MixProject do
      use Mix.Project

      def project do
        [
          app: :bluez_consumer, version: "0.0.0", consolidate_protocols: false,
          deps: [
            {:wotex, path: "extracted/wotex", env: :prod, override: true},
            {:wotex_runtime, path: "extracted/wotex_runtime", env: :prod, override: true},
            {:wotex_ble, path: "extracted/wotex_ble", env: :prod, override: true}
          ]
        ]
      end
    end
    """
  end

  defp run_mix!(args) do
    keep =
      ~w(PATH HOME MIX_HOME MIX_REBAR3 HEX_HOME HEX_OFFLINE HEX_NO_UPDATE_CHECK MIX_ENV LANG LC_ALL)

    env = for {name, value} <- System.get_env(), do: {name, if(name in keep, do: value)}
    env = [{"ERL_FLAGS", "+S 4:4"} | List.keydelete(env, "ERL_FLAGS", 0)]
    {output, code} = System.cmd("/usr/local/bin/mix", args, env: env, stderr_to_stdout: true)
    IO.write(output)
    0 = code
  end
end

Wotex.BLE.Check.Provisioned.Install.run(System.argv())
