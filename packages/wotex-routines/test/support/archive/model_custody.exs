defmodule ArchiveModel.Custody do
  @moduledoc false

  @passive [:wotex, :wotex_continuum, :wotex_routines, :ex_maude]
  @components @passive ++
                [
                  :poolboy,
                  :telemetry,
                  :jason,
                  :decimal,
                  :ex_json_schema,
                  :hpax,
                  :mint,
                  :elixir_make,
                  :rustler_precompiled
                ]

  @spec snapshot() :: binary()
  def snapshot do
    running = Enum.map(Application.started_applications(), &elem(&1, 0))
    false = Enum.any?(@passive, &(&1 in running))
    Enum.each(@components, &verify_modules/1)
    "0.5.0" = to_string(Application.spec(:ex_maude, :vsn))
    executable = System.fetch_env!("WOTEX_ROUTINES_MAUDE_PATH")
    expected = System.fetch_env!("WOTEX_ROUTINES_MAUDE_SHA256")
    ^expected = fingerprint(executable)

    # Bind this installation's dependency resolution and the exact installed
    # application descriptors and BEAM files, including transitive dependencies.
    manifest =
      ["mix.lock" | Path.wildcard("_build/test/lib/*/{ebin,consolidated}/*.{app,beam}")]
      |> Enum.sort()
      |> Enum.map(fn path -> {path, fingerprint(path)} end)

    digest = hash(:erlang.term_to_binary(manifest, [:deterministic]))
    Mix.shell().info("model installation #{length(manifest)} files sha256: #{digest}")
    "sha256:" <> digest
  end

  defp verify_modules(app) do
    true = Application.load(app) in [:ok, {:error, {:already_loaded, app}}]
    ebin = Path.join([File.cwd!(), "_build", "test", "lib", Atom.to_string(app), "ebin"])
    ^ebin = Application.app_dir(app, "ebin")
    modules = Application.spec(app, :modules)
    true = is_list(modules) and modules != []

    for module <- modules do
      expected = Path.join(ebin, Atom.to_string(module) <> ".beam")
      actual = List.to_string(:code.which(module))

      if actual != expected do
        # Mix may consolidate protocols into the consumer's own build.
        consolidated =
          Path.join([
            File.cwd!(),
            "_build",
            "test",
            "lib",
            "occurrence_archive_consumer",
            "consolidated",
            Path.basename(expected)
          ])

        ^consolidated = actual
        true = File.regular?(expected) and Protocol.consolidated?(module)
      end
    end

    Mix.shell().info("#{app} #{Application.spec(app, :vsn)} verified modules: #{length(modules)}")
  end

  defp fingerprint(path), do: hash(File.read!(path))
  defp hash(bytes), do: Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
end
