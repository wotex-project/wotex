Code.require_file("../../../bin/support/child_environment.exs", __DIR__)
Code.require_file("../../../bin/support/guest_console.exs", __DIR__)
Code.require_file("../../../bin/support/nerves_guest.exs", __DIR__)

defmodule Wotex.Lab.NervesGuestTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Lab.Check.{GuestConsole, NervesGuest}

  @tag :tmp_dir
  test "a pre-existing directory is never used and a bad loader leaves no guest", %{tmp_dir: root} do
    file = Path.join(root, "bad.elf")
    guest = Path.join(root, "guest")
    File.write!(file, "bad-loader")

    assert_raise File.Error, fn -> NervesGuest.run!(file, file, root) end
    assert_raise RuntimeError, "wrong guest loader", fn -> NervesGuest.run!(file, file, guest) end
    refute File.exists?(guest)
    assert File.read!(file) == "bad-loader"
  end

  @tag :tmp_dir
  test "invalid inputs are refused before creating a workspace", %{tmp_dir: root} do
    file = Path.join(root, "source")
    link = Path.join(root, "link")
    guest = Path.join(root, "guest")
    File.write!(file, "loader")
    File.ln_s!(file, link)

    for path <- [link, root, "relative", guest] do
      assert_raise RuntimeError, ~r/bounded local file/, fn ->
        NervesGuest.run!(path, file, guest)
      end
    end

    assert_raise RuntimeError, ~r/absolute guest workspace/, fn ->
      NervesGuest.run!(file, file, "relative")
    end

    refute File.exists?(guest)
  end

  @tag :tmp_dir
  test "the command deadline applies to a silent process and a failed exit is visible", %{
    tmp_dir: root
  } do
    assert_raise RuntimeError, "guest command timed out", fn ->
      GuestConsole.command!(root, "sleep", ["30"], 50)
    end

    assert_raise RuntimeError, ~r/exited unexpectedly/, fn ->
      GuestConsole.command!(root, "false", [])
    end

    assert "ok" = GuestConsole.command!(root, "printf", ["ok"])
  end

  test "echoes, repeated lines, missing fields and oversized observations never count" do
    for output <- [
          "iex(2)> ",
          ~s|IO.puts(["WO", "TEX1>", json])|,
          "WOTEX1>{}\r\nWOTEX1>{}\r\n",
          "WOTEX2>{}\r\n",
          "WOTEX1>{\"outcomes\":{\"target\":\"rpi5\"}}\n",
          "WOTEX1>" <> String.duplicate("x", 16_385)
        ] do
      assert_raise RuntimeError, "missing or invalid guest observation 1", fn ->
        NervesGuest.observation!(output, 1)
      end
    end
  end
end
