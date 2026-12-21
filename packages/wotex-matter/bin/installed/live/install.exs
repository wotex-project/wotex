Code.require_file("../../archive_members.exs", __DIR__)
Code.require_file("admission.exs", __DIR__)

defmodule InstalledBridge.Install do
  @moduledoc false

  alias InstalledBridge.Admission
  alias Wotex.Matter.Check.ArchiveMembers

  @doc "Installs only externally pinned package archives into an empty consumer."
  @spec run!([String.t()]) :: :ok
  def run!([revision, tree, workspace, core, runtime, matter]) do
    "/consumer" = File.cwd!()
    [] = File.ls!(".")
    "prod" = System.fetch_env!("MIX_ENV")
    "1" = System.fetch_env!("HEX_OFFLINE")
    :ok = Admission.read_only!("/archives")
    :ok = Admission.read_only!("/harness")
    pins = %{"wotex" => core, "wotex_runtime" => runtime, "wotex_matter" => matter}

    archives =
      for {name, hash} <- pins, into: %{} do
        file = "/archives/#{name}.tar"
        %{type: :regular, size: size, links: 1} = File.lstat!(file)
        true = size in 1..16_777_216
        {name, ArchiveMembers.pinned!(file, hash)}
      end

    inputs = Admission.verify!(revision, tree, workspace)
    File.mkdir!("packages")
    ArchiveMembers.install!(:wotex, archives["wotex"], "packages")
    ArchiveMembers.install!(:wotex_runtime, archives["wotex_runtime"], "packages")
    ArchiveMembers.install_build!(archives["wotex_matter"], inputs, "packages")

    File.write!("mix.exs", project(), [:exclusive])
    File.cp!("packages/wotex_matter/mix.lock", "mix.lock")

    metadata = %{
      "revision" => revision,
      "tree" => tree,
      "workspace" => workspace,
      "archives" => pins
    }

    File.write!("installation.json", JSON.encode!(metadata), [:exclusive])
  end

  defp project do
    """
    defmodule InstalledBridge.MixProject do
      use Mix.Project

      def project do
        [
          app: :installed_bridge,
          version: "0.0.0",
          elixir: "~> 1.18",
          deps: [
            {:wotex, path: "packages/wotex", override: true},
            {:wotex_runtime, path: "packages/wotex_runtime", override: true},
            {:wotex_matter, path: "packages/wotex_matter"}
          ]
        ]
      end
    end
    """
  end
end

:ok = InstalledBridge.Install.run!(System.argv())
