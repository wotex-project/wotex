for source <-
      ~w(child_environment guest_console firmware_runtime nerves_firmware nerves_guest nerves_board) do
  Code.require_file("support/#{source}.exs", __DIR__)
end

case System.argv() do
  [
    "--target",
    target,
    "--firmware",
    firmware,
    "--sha256",
    expected,
    "--kernel",
    kernel,
    "--workspace",
    workspace
  ] ->
    target
    |> Wotex.Lab.Check.NervesBoard.run!(firmware, expected, kernel, workspace)
    |> JSON.encode!()
    |> IO.puts()

  _ ->
    Mix.raise(
      "expected --target BOARD --firmware FILE --sha256 DIGEST --kernel FILE --workspace NEW_DIRECTORY"
    )
end
