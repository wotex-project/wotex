defmodule InstalledZigbee.MixProject do
  use Mix.Project

  @spec project() :: keyword()
  def project do
    unless Mix.target() in [:rpi5, :rpi3, :rpi4] and Mix.env() == :prod do
      Mix.raise("expected the selected target with MIX_ENV=prod")
    end

    [
      app: :installed_zigbee,
      version: "0.0.0",
      elixir: "~> 1.18",
      archives: [nerves_bootstrap: "1.15.0"],
      aliases: ["target.build": ["compile --warnings-as-errors", &verify_target/1]],
      deps: [
        {:nerves, "1.15.0", runtime: false},
        {:nerves_system_rpi5, "2.1.2", runtime: false, targets: :rpi5},
        {:nerves_system_rpi3, "2.1.2", runtime: false, targets: :rpi3},
        {:nerves_system_rpi4, "2.1.2", runtime: false, targets: :rpi4},
        {:wotex_zigbee, path: "../wotex_zigbee"}
      ]
    ]
  end

  # Read the active environment only inside the selected Nerves build.
  defp verify_target([]) do
    {system, toolchain} =
      case Mix.target() do
        :rpi5 -> {:nerves_system_rpi5, :nerves_toolchain_aarch64_nerves_linux_gnu}
        :rpi3 -> {:nerves_system_rpi3, :nerves_toolchain_armv7_nerves_linux_gnueabihf}
        :rpi4 -> {:nerves_system_rpi4, :nerves_toolchain_aarch64_nerves_linux_gnu}
      end

    for {app, version} <- [
          {system, ~c"2.1.2"},
          {toolchain, ~c"15.3.1"},
          nerves: ~c"1.15.0",
          nerves_bootstrap: ~c"1.15.0",
          circuits_uart: ~c"1.7.0",
          elixir_make: ~c"0.10.1"
        ] do
      {:ok, ^version} = :application.get_key(app, :vsn)
    end

    path = System.fetch_env!("NERVES_SYSTEM")
    true = Path.basename(path) == "#{system}-portable-2.1.2"

    true =
      String.starts_with?(Path.basename(System.fetch_env!("NERVES_TOOLCHAIN")), "#{toolchain}-")

    File.write!("system.path", path, [:exclusive])
  end
end
