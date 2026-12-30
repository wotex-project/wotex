defmodule WotexLabWorkbenchWeb.RehearsalLiveTest do
  @moduledoc false

  use WotexLabWorkbenchWeb.ConnCase, async: false

  alias WotexLabWorkbench.{Rehearsals, Sessions}
  alias WotexLabWorkbenchWeb.Plugs.SessionToken

  setup %{conn: conn} do
    conn = get(conn, "/")
    token = get_session(conn, SessionToken.key())
    on_exit(fn -> Sessions.revoke(token) end)
    %{conn: recycle(conn), token: token}
  end

  test "entering, changing and resetting does not start a room", %{conn: conn, token: token} do
    {:ok, board, _} = live(conn, "/")
    assert has_element?(board, "a[href='/rehearsal']", "Rehearse a change")
    {:ok, view, _} = live(conn, "/rehearsal")
    refute has_element?(view, "#wl-workspace")
    assert has_element?(view, "#reading-light", "19999 mlx")
    assert has_element?(view, "#reading-level", "0 %")

    choose(view, "sample-motion-1")
    assert has_element?(view, "#rehearsal-outcome", "Set the lamp level to 65%?")
    choose(view, "lose")
    refute has_element?(view, "#rehearse-accept")
    assert has_element?(view, "#rehearsal-outcome", "Reply lost")
    choose(view, "sample-level-1")
    assert has_element?(view, "#rehearsal-outcome", "No credit")
    choose(view, "advance-1")
    choose(view, "sample-level-1")
    assert has_element?(view, "#rehearsal-outcome", "Feedback matches")
    choose(view, "reset")
    refute has_element?(view, "#step-4")
    assert {:ok, %{room: nil}} = Sessions.verify(token)
  end

  test "a shared room survives a separate trace and a fresh mount", %{conn: conn, token: token} do
    {:ok, board, _} = live(conn, "/")
    render_click(element(board, "button[phx-click='start_room']"))
    assert {:ok, %{room: room}} = Sessions.verify(token)
    assert is_pid(room)
    {:ok, first, _} = live(conn, "/rehearsal")
    choose(first, "sample-motion-1")
    {:ok, other, _} = live(conn, "/rehearsal")
    refute has_element?(other, "#step-4")
    choose(other, "example-audio")
    assert has_element?(other, "#reading-volume")
    assert has_element?(first, "#rehearse-accept")
    assert {:ok, %{room: ^room}} = Sessions.verify(token)
    assert Process.alive?(room)
  end

  test "a click belongs to one view and revision, including after reset", %{conn: conn} do
    {:ok, first, _} = live(conn, "/rehearsal")
    {:ok, other, _} = live(conn, "/rehearsal")
    choose(first, "sample-motion-1")
    choose(other, "sample-motion-1")
    attrs = %{"revision" => revision(first), "choice" => "accept"}

    for bad <- [
          Map.put(attrs, "extra", 1),
          %{attrs | "choice" => []},
          %{},
          %{attrs | "choice" => "other"}
        ] do
      render_hook(first, "choose", bad)
      assert has_element?(first, "#rehearsal-notice")
      assert has_element?(first, "#rehearse-accept")
    end

    render_hook(other, "choose", attrs)
    assert has_element?(other, "#rehearsal-notice")
    assert has_element?(other, "#rehearse-accept")
    choose(first, "reset")
    choose(first, "sample-motion-1")
    render_hook(first, "choose", attrs)
    assert has_element?(first, "#rehearse-accept")
    choose(first, "accept")
    refute has_element?(first, "#rehearsal-notice")
    assert has_element?(first, "#rehearsal-outcome", "Reply accepted")
  end

  test "revocation removes the current trace even for unknown commands", %{conn: conn, token: token} do
    {:ok, view, _} = live(conn, "/rehearsal")
    choose(view, "sample-motion-1")
    :ok = Sessions.revoke(token)
    render_hook(view, "forged", %{})
    assert has_element?(view, ".wl-denied", "Session denied")
    refute has_element?(view, "#rehearsal-trace")
    refute has_element?(view, "#rehearse-accept")
  end

  test "examples share the decision engine and reset all readings", %{conn: conn} do
    {:ok, view, _} = live(conn, "/rehearsal")

    for {id, trigger, feedback} <- [
          {"split", "motion", "level"},
          {"cover", "request", "position"},
          {"audio", "quiet", "volume"}
        ] do
      choose(view, "example-#{id}")
      choose(view, "sample-#{trigger}-1")
      choose(view, "accept")
      choose(view, "advance-1")
      choose(view, "sample-#{feedback}-0")
      assert has_element?(view, "#rehearsal-outcome", "Feedback differs")
      choose(view, "sample-manual-0")
      assert has_element?(view, "#rehearsal-outcome", "Manual hold")
      choose(view, "advance-10000")
      refute has_element?(view, "#rehearsal-outcome", "Manual hold")
    end

    choose(view, "example-monitor")
    choose(view, "sample-energy-1")
    assert has_element?(view, "#reading-energy", "resets 1")
    refute has_element?(view, "#rehearse-accept")
    choose(view, "advance-16000")
    assert has_element?(view, "#reading-power", "stale")
    choose(view, "disconnect-meter")
    assert has_element?(view, "#reading-energy", "offline")
    assert has_element?(view, "#rehearse-sample-energy-0[disabled]")
    choose(view, "replace-meter")
    choose(view, "sample-energy-0")
    assert has_element?(view, "#reading-energy", "fresh")
    refute has_element?(view, "#reading-energy", "resets 1")
  end

  test "a full trace exposes only a fresh start" do
    assert :error = Rehearsals.new("unknown")
    {:ok, initial} = Rehearsals.new("combined")
    assert :error = Rehearsals.choose(initial, "accept")
    assert :error = Rehearsals.choose(initial, "example-unknown")

    full =
      Enum.reduce(4..128, initial, fn _, state ->
        {:ok, next} = Rehearsals.choose(state, "advance-1")
        next
      end)

    assert full.full
    assert map_size(full.choices) == 0
    assert :error = Rehearsals.choose(full, "advance-1")
    assert {:ok, ^initial} = Rehearsals.choose(full, "reset")
  end

  defp choose(view, choice), do: render_click(element(view, "#rehearse-#{choice}"))

  defp revision(view) do
    [revision] =
      view
      |> render()
      |> LazyHTML.from_document()
      |> LazyHTML.query("#rehearse-accept")
      |> LazyHTML.attribute("phx-value-revision")

    revision
  end
end
