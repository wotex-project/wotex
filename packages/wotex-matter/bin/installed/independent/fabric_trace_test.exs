Code.require_file("fabric_trace.exs", __DIR__)

defmodule InstalledBridge.FabricTraceTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias InstalledBridge.FabricTrace

  @first <<1::128>>
  @next <<2::128>>
  @light {:read, 3, 6, 0}
  @sensor {:read, 4, 1026, 0}
  @on {:invoke, 3, 6, 1}

  test "readbacks may precede the reply on either fabric and only pay for their own reports" do
    trace = watches()
    send_request("a", 3, @on)
    send_request("b", 4)
    send_request("a", 5)
    trace = FabricTrace.step!(trace, "a", "on", nil)
    trace = FabricTrace.step!(trace, "b", "report", nil)

    assert_raise ExUnit.AssertionError, fn -> FabricTrace.step!(trace, "b", "report", nil) end
    trace = FabricTrace.step!(trace, "a", "report", nil)
    assert :ok = FabricTrace.finish!(trace)
  end

  test "a matching direct read cannot also establish a separate report" do
    trace = watches()
    send_request("a", 3)
    trace = FabricTrace.step!(trace, "a", "light", nil)
    assert_raise ExUnit.AssertionError, fn -> FabricTrace.step!(trace, "a", "report", nil) end

    # A peer must not stand in for the other controller.
    send_request("b", 4)
    assert_raise ExUnit.AssertionError, fn -> FabricTrace.step!(trace, "a", "light", nil) end
  end

  test "duplicate tickets, extra commands, unobserved paths and unknown principals fail closed" do
    trace = watches()

    for {id, path, changes} <- [
          {1, @light, %{}},
          {3, @on, %{}},
          {4, @sensor, %{}},
          {5, @light, %{generation: @next}},
          {6, @light, %{principal: %{auth_mode: :case, subject: 0, is_commissioning: false}}}
        ] do
      send_request("a", id, path, changes)
      assert_raise ExUnit.AssertionError, fn -> FabricTrace.step!(trace, "a", "quiet", nil) end
    end
  end

  test "reopen forgets watch credits and rejects late observations" do
    trace = watches()
    send_request("a", 3)
    trace = FabricTrace.step!(trace, "a", "quiet", nil)
    assert_raise ExUnit.AssertionError, fn -> FabricTrace.open!(trace, @first) end
    next = FabricTrace.open!(trace, @next)
    assert next.last == %{}
    assert next.watched == %{}
    send_request("a", 4, @light, %{}, :policy_only)
    assert_raise ExUnit.AssertionError, fn -> FabricTrace.step!(next, "a", "light", nil) end
    send_request("a", 5, @light, %{generation: @next}, :policy_only)
    assert_raise ExUnit.AssertionError, fn -> FabricTrace.step!(next, "a", "quiet", nil) end
    send_request("b", 1, @light, %{generation: @next})
    assert :ok = next |> FabricTrace.step!("b", "light", nil) |> FabricTrace.finish!()
  end

  test "the replacement must be authorized independently and cannot reuse either identity" do
    trace = FabricTrace.replace!(watches())
    refute Map.has_key?(trace.last, "b")
    refute Map.has_key?(trace.watched, "b")
    old = scope("b")
    newer = %{old | root_public_key: bytes(3, 65), noc_sha256: bytes(3, 32)}

    for scope <- [
          old,
          %{newer | root_public_key: old.root_public_key},
          %{newer | noc_sha256: old.noc_sha256}
        ] do
      send_request("b", 3, @light, %{fabric_scope: scope}, :policy_only)
      assert_raise ExUnit.AssertionError, fn -> FabricTrace.step!(trace, "b", "light", nil) end
    end

    send_request("b", 4, @light, %{fabric_scope: newer})
    assert :ok = trace |> FabricTrace.step!("b", "light", nil) |> FabricTrace.finish!()
  end

  test "report reads share a fixed budget across generations" do
    trace = watches()
    for id <- 3..256, do: send_request("a", id)
    full = FabricTrace.step!(trace, "a", "quiet", nil)
    assert MapSet.size(full.seen) == 256
    send_request("b", 257)
    assert_raise ExUnit.AssertionError, fn -> FabricTrace.step!(full, "b", "quiet", nil) end
  end

  defp watches do
    trace = FabricTrace.open!(nil, @first)
    send_request("a", 1)
    trace = FabricTrace.step!(trace, "a", "watch", nil)
    send_request("b", 2)
    FabricTrace.step!(trace, "b", "watch", nil)
  end

  defp send_request(who, id, path \\ @light, changes \\ %{}, mode \\ :all) do
    {operation, endpoint, cluster, member} = path

    request =
      Map.merge(
        %{
          id: id,
          generation: @first,
          path: %{endpoint: endpoint, cluster: cluster, member: member},
          operation: operation,
          fabric_scope: scope(who),
          principal: %{
            auth_mode: :case,
            subject: if(who == "a", do: 770_001, else: 770_002),
            is_commissioning: false
          }
        },
        changes
      )

    context = %{request_id: "r-#{id}", metadata: %{matter_bridge: %{request: request}}}

    {op, name} =
      case path do
        @on -> {:invokeaction, "set"}
        @light -> {:readproperty, "value"}
        @sensor -> {:readproperty, "temperature"}
      end

    send(self(), {:bridge_policy, request, context})

    if mode == :all do
      send(self(), {:bridge_handler, self(), op, name, context})
      send(self(), {:bridge_approved, context.request_id, {:ok, :applied}})
    end
  end

  defp scope(who) do
    i = if who == "a", do: 1, else: 2

    %{
      fabric_id: 54 + i,
      bridge_node: 780_000 + i,
      root_public_key: bytes(i, 65),
      noc_sha256: bytes(i, 32)
    }
  end

  defp bytes(value, count), do: :binary.copy(<<value>>, count)
end
