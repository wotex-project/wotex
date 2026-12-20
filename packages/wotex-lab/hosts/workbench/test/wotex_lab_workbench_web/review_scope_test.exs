defmodule WotexLabWorkbenchWeb.ReviewScopeTest do
  @moduledoc false

  use WotexLabWorkbenchWeb.ConnCase, async: false

  alias WotexLabWorkbench.{Experiments, Room, Sessions}
  alias WotexLabWorkbenchWeb.Plugs.SessionToken

  setup %{conn: conn} do
    conn = get(conn, "/")
    token = get_session(conn, SessionToken.key())
    on_exit(fn -> Sessions.revoke(token) end)
    {room, run} = pending(token)
    %{conn: recycle(conn), token: token, room: room, run: run}
  end

  test "an old result cannot cancel the same Run number in a new room", ctx do
    {:ok, view, _} = live(ctx.conn, "/runs/run-1")
    {:ok, _} = Sessions.end_room(ctx.token, ctx.room)
    {room, run} = pending(ctx.token)
    assert ctx.run.id == run.id
    assert ctx.run.decision["id"] == run.decision["id"]
    render_click(element(view, "button[phx-click=cancel]"))
    assert [^run] = Room.runs(room)
  end

  test "a Run result cannot approve a decision before review", ctx do
    {:ok, view, _} = live(ctx.conn, "/runs/run-1")
    render_hook(view, "approve", approval(ctx.run))
    assert Room.runs(ctx.room) == [ctx.run]
  end

  test "a different view cannot send either review command", ctx do
    {:ok, view, _} = live(ctx.conn, "/experiments")
    render_hook(view, "cancel", cancellation(ctx.run))
    render_hook(view, "approve", approval(ctx.run))
    assert Room.runs(ctx.room) == [ctx.run]
  end

  test "passive refresh cannot rebind a delayed decision to replacement work", ctx do
    {:ok, view, _} = live(ctx.conn, "/runs/run-1?view=review")
    {:ok, _} = Sessions.end_room(ctx.token, ctx.room)
    {room, run} = pending(ctx.token)
    send(view.pid, :refresh_pins)
    assert has_element?(view, "input[name=review_id][value='#{run.review_id}']")
    render_hook(view, "cancel", cancellation(ctx.run))
    assert [^run] = Room.runs(room)
    render_click(element(view, "button[phx-click=cancel]"))
    assert [%{status: :cancelled}] = Room.runs(room)
  end

  test "a second session cannot substitute a review or use an unrelated operation", ctx do
    {:ok, other} = Sessions.open()
    on_exit(fn -> Sessions.revoke(other.token) end)
    {room, run} = pending(other.token)
    assert ctx.run.id == run.id and ctx.run.review_id != run.review_id

    for {id, key, operation} <- [
          {run.id, ctx.run.review_id, {:approve, approval(run)}},
          {run.id, ctx.run.review_id, :cancel},
          {run.id, nil, :cancel},
          {run.id, run.review_id, {:approve, :invalid}},
          {run.id, run.review_id, :unrelated},
          {"run-2", run.review_id, :cancel}
        ] do
      assert {:error, %{code: :review_mismatch}} = Room.review(room, id, key, operation)
    end

    assert [^run] = Room.runs(room)
    assert Room.runs(ctx.room) == [ctx.run]
  end

  test "only closed events with the pending identity reach the policy", ctx do
    {:ok, view, _} = live(ctx.conn, "/runs/run-1?view=review")

    for {event, original} <- [{"approve", approval(ctx.run)}, {"cancel", cancellation(ctx.run)}],
        params <- [
          %{},
          Map.delete(original, "review_id"),
          %{original | "review_id" => nil},
          Map.put(original, "extra", ""),
          Map.put(original, "value", "unexpected")
        ] do
      render_hook(view, event, params)
      assert Room.runs(ctx.room) == [ctx.run]
    end

    render_hook(view, "approve", %{approval(ctx.run) | "revision" => "0"})
    assert Room.runs(ctx.room) == [ctx.run]
    render_click(element(view, "button[phx-click=cancel]"))
    assert [%{status: :cancelled, review_id: nil}] = Room.runs(ctx.room)
  end

  test "competing approvals consume one review and never reopen it", ctx do
    %{room: room, run: run} = ctx
    approve = fn -> Room.review(room, run.id, run.review_id, {:approve, approval(run)}) end
    replies = [Task.async(approve), Task.async(approve)] |> Task.await_many()

    assert [{:ok, %{status: :dispatched, review_id: nil} = result}] =
             Enum.filter(replies, &match?({:ok, _}, &1))

    assert {:error, %{code: :review_mismatch}} = Enum.find(replies, &match?({:error, _}, &1))
    assert {:error, %{code: :review_mismatch}} = Room.review(room, run.id, run.review_id, :cancel)
    assert [^result] = Room.runs(room)
  end

  defp pending(token) do
    {:ok, %{room: room}} = Sessions.admit(token, :run)
    {:ok, experiment} = Experiments.fetch("smart_room")
    {:ok, params} = Experiments.admit(experiment, %{})
    {:ok, run} = Room.start_run(room, experiment.id, params)
    assert run.status == :awaiting_approval
    {room, run}
  end

  defp cancellation(run), do: %{"id" => run.id, "review_id" => run.review_id}

  defp approval(run) do
    %{
      "run_id" => run.id,
      "review_id" => run.review_id,
      "decision_id" => run.decision["id"],
      "proposal_digest" => run.decision["proposal_digest"],
      "revision" => Integer.to_string(run.decision["state_revision"]),
      "expires_at" => Integer.to_string(run.decision["expires_at"])
    }
  end
end
