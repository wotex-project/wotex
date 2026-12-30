Code.require_file("support/child_environment.exs", __DIR__)
Code.require_file("support/guest_console.exs", __DIR__)
Code.require_file("support/nerves_guest.exs", __DIR__)

case System.argv() do
  ["--firmware", firmware, "--loader", loader, "--workspace", workspace] ->
    firmware
    |> Wotex.Lab.Check.NervesGuest.run!(loader, workspace)
    |> JSON.encode!()
    |> IO.puts()

  _ ->
    Mix.raise("expected --firmware FILE --loader FILE --workspace NEW_DIRECTORY")
end
