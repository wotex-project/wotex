Code.require_file("support/child_environment.exs", __DIR__)
Code.require_file("support/guest_console.exs", __DIR__)
Code.require_file("support/firmware_runtime.exs", __DIR__)
Code.require_file("support/nerves_firmware.exs", __DIR__)

case System.argv() do
  ["--target", target, "--firmware", firmware, "--workspace", workspace] ->
    target
    |> Wotex.Lab.Check.NervesFirmware.run!(firmware, workspace)
    |> JSON.encode!()
    |> IO.puts()

  _ ->
    Mix.raise("expected --target TARGET --firmware FILE --workspace NEW_DIRECTORY")
end
