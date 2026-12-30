defmodule Wotex.Zigbee.Check.Nerves.Guest do
  @moduledoc false

  alias Wotex.Zigbee.Check.Nerves.Target

  @image "python@sha256:df5f432ededef71dda688441d1e57f631b2427541ac6cce5cf65da41745d3f76"
  @options ~w(run --rm --init --pull=never --read-only --network=none --user=65532:65532
              --cap-drop=ALL --security-opt=no-new-privileges --pids-limit=160 --memory=768m)

  @spec image() :: String.t()
  def image, do: @image

  @spec run!(map(), String.t(), pos_integer(), String.t()) :: map()
  def run!(%{target: target} = build, suite, count, driver) do
    elixir = Path.expand("../..", List.to_string(:code.lib_dir(:elixir)))

    mounts = [
      {build.system, "/sysroot"},
      {Path.join([build.system, "lib", target.loader]), "/lib/" <> target.loader},
      {Path.join(elixir, "bin"), "/tool/bin"},
      {Path.join(elixir, "lib"), "/tool/lib"},
      {build.bundle, "/bundle"}
    ]

    args =
      @options ++
        [
          "--platform=#{target.platform}",
          "--tmpfs=/tmp:rw,mode=1777,nosuid,nodev,noexec,size=32m",
          "--tmpfs=#{Target.mount!(build.consumer)}:rw,mode=1777,nosuid,nodev,noexec,size=64m",
          "--env=CONSUMER=#{build.consumer}",
          "--env=HOME=/tmp",
          "--env=LD_LIBRARY_PATH=/sysroot/lib:/sysroot/usr/lib"
        ] ++
        Enum.map(mounts, fn {source, destination} ->
          "--mount=type=bind,src=#{Target.mount!(source)},dst=#{destination},readonly"
        end) ++
        [
          @image,
          "timeout",
          "-k",
          "5",
          "180",
          "sh",
          "/bundle/run.sh",
          target.architecture,
          System.version(),
          suite
        ]

    case System.cmd("docker", args) do
      {output, 0} ->
        receipt = output |> String.split("\n", trim: true) |> List.last()
        Target.receipt!(receipt, count, driver)

      {output, status} ->
        Mix.raise("#{suite} guest failed (#{status})\n#{String.slice(output, -2000, 2000)}")
    end
  end
end
