defmodule Wotex.Zigbee.FirmwareTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Zigbee
  alias Wotex.Zigbee.{Config, Error, Firmware, Owner, TestStartupSerial}

  @sha256 <<3::256>>
  @version {2, 0, 3, 2, 0}
  @id "simulated-coordinator"
  @observation %{device_id: @id, version: @version, sha256: @sha256}

  test "pin construction is inert and copied or incomplete configuration fails before opening" do
    for bad <- [<<>>, <<0::248>>, <<0::264>>, :missing, Base.encode16(@sha256)] do
      assert {:error, %Error{kind: :invalid_config}} = Firmware.new(self(), bad)
    end

    assert {:error, %Error{}} = Firmware.new(make_ref(), @sha256)
    assert {:error, %Error{}} = Firmware.reply(:invalid, :unavailable)
    refute Firmware.valid?(nil)
    config = config()
    pin = config.firmware
    assert Firmware.valid?(pin)
    refute inspect(pin) =~ inspect(@sha256)

    for bad <- [
          Map.delete(config, :serial_options),
          Map.put(config, :unknown, true),
          Map.put(Map.delete(config, :device_id), :device, @id),
          %{config | firmware: %{}},
          %{config | firmware: %{pin | sha256: <<1>>}},
          %{config | firmware: Map.delete(pin, :verifier)},
          %{config | firmware: Map.put(pin, :extra, true)}
        ] do
      refute Config.valid?(bad)
      assert {:error, %Error{kind: :invalid_config}} = Zigbee.open(bad)
    end

    refute Config.valid?(%{})
    refute_received _
  end

  test "legacy startup records version only, and the live owner fences identity by epoch" do
    assert {:ok, handle} = Zigbee.open(%{config() | firmware: nil})

    assert {:ok, %{device_id: @id, version: @version, owner_epoch: epoch, sha256: nil}} =
             Zigbee.firmware(handle)

    assert epoch == handle.epoch
    assert {:error, %Error{kind: :stale_handle}} = Zigbee.firmware(%{handle | epoch: make_ref()})
    assert {:error, %Error{kind: :stale_handle}} = Zigbee.firmware(%{})
    refute_received {:zigbee_firmware, _}
    assert :ok = Zigbee.close(handle)
    assert {:error, %Error{kind: :coordinator_lost}} = Zigbee.firmware(handle)
  end

  test "a fresh observation binds this serial epoch once and cannot authorize a reconnect" do
    {owner, challenge} = challenge()

    assert %{device_id: @id, version: @version, owner_epoch: epoch, deadline_ms: deadline} =
             challenge

    assert is_integer(deadline)
    assert map_size(challenge) == 5
    refute Map.has_key?(challenge, :sha256)
    assert {:error, %Error{kind: :coordinator_lost}} = Zigbee.handle(owner)

    assert {:error, %Error{kind: :coordinator_lost}} =
             GenServer.call(owner, {:firmware, epoch, []})

    assert :ok = Firmware.reply(challenge, {:ok, @observation})
    assert :ok = Firmware.reply(challenge, :unavailable)
    assert {:ok, handle} = Owner.ready(owner, 1_000)
    assert {:ok, %{owner_epoch: ^epoch, sha256: @sha256}} = Zigbee.firmware(handle)
    assert {:ok, _} = Zigbee.active_endpoints(handle, 0x1234, 500)
    assert :ok = Zigbee.close(handle)

    {next, fresh} = challenge()
    refute fresh.owner_epoch == epoch
    refute fresh.reply_to == challenge.reply_to
    assert :ok = Firmware.reply(challenge, {:ok, @observation})
    assert {:error, %Error{}} = Zigbee.handle(next)
    assert :ok = Firmware.reply(fresh, :unavailable)
    assert {:error, %Error{kind: :firmware_unavailable}} = Owner.ready(next, 1_000)
  end

  test "wrong artifact, device or version and malformed observations close once without fallback" do
    for observation <- [
          %{@observation | sha256: <<4::256>>},
          %{@observation | device_id: "another"},
          %{@observation | version: {2, 0, 3, 2, 1}},
          %{@observation | version: {2.0, 0, 3, 2, 0}},
          Map.put(@observation, :extra, "private-canary"),
          Map.delete(@observation, :device_id),
          "private-canary"
        ] do
      {owner, challenge} = challenge()
      :ok = Firmware.reply(challenge, {:ok, observation})
      result = Owner.ready(owner, 500)
      assert {:error, %Error{kind: :firmware_mismatch}} = result
      refute inspect(result) =~ "private-canary"
      assert_receive {:serial_callback, :close, ^owner}
      refute_received {:serial_callback, :close, ^owner}
      refute_received {:serial_write, _}
    end
  end

  test "bad version or an unavailable verifier cannot grant a handle" do
    assert {:error, %Error{kind: :version_mismatch}} =
             Zigbee.open(config(serial: [version: {2, 0, 3, 2, 1}]))

    refute_received {:zigbee_firmware, _}
    dead = spawn(fn -> :ok end)
    wait_for_exit(dead)
    assert {:error, %Error{kind: :firmware_unavailable}} = Zigbee.open(config(verifier: dead))
  end

  test "verifier loss is redacted and cancels negotiation before its deadline" do
    test = self()

    verifier =
      spawn(fn ->
        receive do
          {:zigbee_firmware, challenge} ->
            send(test, {:challenge, challenge})
            exit("private-canary")
        end
      end)

    assert {:error, %Error{kind: :firmware_unavailable}} = Zigbee.open(config(verifier: verifier))
    assert_received {:challenge, _}
    assert_received {:serial_callback, :close, _}
    refute_received {:serial_callback, :close, _}
  end

  test "a shortened ready deadline and a late queued observation cannot extend startup" do
    {first, _} = challenge()
    assert {:error, %Error{kind: :timeout}} = Owner.ready(first, 15)
    assert_receive {:serial_callback, :close, ^first}

    {owner, challenge} = challenge(timeout_ms: 200)
    :ok = :sys.suspend(owner)
    :ok = Firmware.reply(challenge, {:ok, @observation})
    Process.sleep(max(challenge.deadline_ms - System.monotonic_time(:millisecond), 0) + 1)
    :ok = :sys.resume(owner)
    assert {:error, %Error{kind: :timeout}} = Owner.ready(owner, 500)
    assert_receive {:serial_callback, :close, ^owner}
  end

  test "serial loss, reset and caller death remain observable while waiting for the verifier" do
    for action <- [:disconnect, :reset, :caller] do
      config = config()
      opener = spawn(fn -> Zigbee.open(config) end)
      assert_receive {:serial_callback, :open, owner}
      assert_receive {:serial_open, port, _}
      assert_receive {:zigbee_firmware, challenge}

      case action do
        :disconnect -> send(port, {:disconnect, :lost})
        :reset -> send(port, {:inject, <<0xFE, 0, 0x41, 0x80, 0xC1>>})
        :caller -> Process.exit(opener, :kill)
      end

      wait_for_exit(owner)
      wait_for_exit(opener)
      assert_receive {:serial_callback, :close, ^owner}
      assert :ok = Firmware.reply(challenge, {:ok, @observation})
      refute_received {:serial_callback, :close, ^owner}
    end
  end

  defp challenge(opts \\ []) do
    assert {:ok, owner} = Owner.start(config(opts))
    assert_receive {:serial_write, <<0xFE, 0, 0x21, 2, 0x23>>}, 1_000
    assert_receive {:zigbee_firmware, challenge}, 1_000
    {owner, challenge}
  end

  defp config(opts \\ []) do
    {:ok, pin} = Firmware.new(Keyword.get(opts, :verifier, self()), @sha256)

    {:ok, config} =
      Config.new(
        serial: TestStartupSerial,
        serial_options: [test_pid: self()] ++ Keyword.get(opts, :serial, []),
        device_id: @id,
        expected_version: @version,
        firmware: pin,
        timeout_ms: Keyword.get(opts, :timeout_ms, 2_000)
      )

    config
  end

  defp wait_for_exit(pid) do
    monitor = Process.monitor(pid)
    assert_receive {:DOWN, ^monitor, :process, ^pid, _}, 1_000
  end
end
