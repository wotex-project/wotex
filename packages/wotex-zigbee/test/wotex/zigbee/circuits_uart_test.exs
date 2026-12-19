defmodule Wotex.Zigbee.CircuitsUARTTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Zigbee.{Config, Owner}
  alias Wotex.Zigbee.Serial.CircuitsUART
  alias Wotex.Zigbee.TestUART

  @device %{
    vendor_id: 0x0451,
    product_id: 0x16A8,
    serial_number: "coordinator-001"
  }
  @options [
    baud_rate: 115_200,
    data_bits: 8,
    stop_bits: 1,
    parity: :none,
    flow_control: :rts_cts,
    vendor_id: 0x0451,
    product_id: 0x16A8,
    uart_module: TestUART
  ]

  setup do
    fixture = TestUART.start_fixture(self(), %{"/dev/cu.test" => @device})
    on_exit(fn -> TestUART.stop_fixture(fixture) end)
    :ok
  end

  test "opens exact hardware identity and forwards raw bytes and disconnect" do
    assert {:ok, port} = CircuitsUART.open("coordinator-001", @options, self())

    assert_receive {:uart_open, uart, "/dev/cu.test", uart_options}
    assert uart_options[:speed] == 115_200
    assert uart_options[:flow_control] == :hardware
    assert uart_options[:active]
    assert uart_options[:id] == :pid

    send(port, {:circuits_uart, uart, <<0xFE, 0, 1>>})
    assert_receive {:zigbee_serial, ^port, <<0xFE, 0, 1>>}

    assert :ok = CircuitsUART.write(port, <<1, 2, 3>>)
    assert_receive {:uart_write, ^uart, <<1, 2, 3>>}

    monitor = Process.monitor(port)
    send(port, {:circuits_uart, uart, {:error, :eio}})
    assert_receive {:zigbee_serial_down, ^port, :eio}
    assert_receive {:uart_close, ^uart}
    assert_receive {:DOWN, ^monitor, :process, ^port, :normal}
  end

  test "refuses missing, ambiguous and incomplete identities without opening" do
    assert {:error, :identity_not_found} = CircuitsUART.open("other", @options, self())
    assert {:error, :invalid_options} = CircuitsUART.open("coordinator-001", [], self())

    assert {:error, :invalid_options} =
             CircuitsUART.open(
               "coordinator-001",
               Keyword.put(@options, :uart_module, :missing),
               self()
             )

    assert {:error, :invalid_options} = CircuitsUART.open(1, @options, self())
    assert {:error, :invalid_data} = CircuitsUART.write(self(), :not_bytes)

    Agent.update(:persistent_term.get({TestUART, :fixture}), fn state ->
      %{state | ports: %{"a" => @device, "b" => @device}}
    end)

    assert {:error, :ambiguous_identity} = CircuitsUART.open("coordinator-001", @options, self())
    refute_receive {:uart_open, _, _, _}
  end

  test "refuses multiple USB interfaces with the same identity" do
    fixture = :persistent_term.get({TestUART, :fixture})

    Agent.update(fixture, fn state ->
      %{
        state
        | ports: %{
            "/dev/cu.test" => @device,
            "/dev/tty.test" => @device,
            "/dev/cu.other" => @device
          }
      }
    end)

    assert {:error, :ambiguous_identity} = CircuitsUART.open("coordinator-001", @options, self())
    refute_receive {:uart_open, _, _, _}
  end

  test "a macOS dial-in and callout pair selects only the callout port" do
    fixture = :persistent_term.get({TestUART, :fixture})

    Agent.update(fixture, fn state ->
      %{
        state
        | ports: %{"/dev/cu.test" => @device, "/dev/tty.test" => @device},
          ports_after_open: %{"/dev/cu.test" => @device, "/dev/tty.test" => @device}
      }
    end)

    assert {:ok, port} = CircuitsUART.open("coordinator-001", @options, self())
    assert_receive {:uart_open, uart, "/dev/cu.test", _}
    assert :ok = CircuitsUART.close(port)
    assert_receive {:uart_close, ^uart}
  end

  test "refuses an identity that changes after opening and releases the port" do
    fixture = :persistent_term.get({TestUART, :fixture})
    Agent.update(fixture, &Map.put(&1, :ports_after_open, %{}))

    assert {:error, :identity_not_found} =
             CircuitsUART.open("coordinator-001", @options, self())

    assert_receive {:uart_open, uart, "/dev/cu.test", _}
    assert_receive {:uart_close, ^uart}
  end

  test "refuses a re-enumerated port path even when USB identifiers match" do
    fixture = :persistent_term.get({TestUART, :fixture})
    Agent.update(fixture, &Map.put(&1, :ports_after_open, %{"/dev/cu.other" => @device}))

    assert {:error, :identity_changed} =
             CircuitsUART.open("coordinator-001", @options, self())

    assert_receive {:uart_open, uart, "/dev/cu.test", _}
    assert_receive {:uart_close, ^uart}
  end

  test "returns open and write failures and closes when its owner exits" do
    fixture = :persistent_term.get({TestUART, :fixture})
    Agent.update(fixture, &Map.put(&1, :open_result, {:error, :eacces}))
    assert {:error, :eacces} = CircuitsUART.open("coordinator-001", @options, self())
    assert_receive {:uart_open, uart, _, _}
    assert_receive {:uart_close, ^uart}

    Agent.update(fixture, fn state -> %{state | open_result: :ok, write_result: {:error, :eio}} end)

    owner =
      spawn(fn ->
        receive do
          :stop -> :ok
        end
      end)

    assert {:ok, port} = CircuitsUART.open("coordinator-001", @options, owner)
    monitor = Process.monitor(port)
    assert {:error, :serial_write_failed} = CircuitsUART.write(port, <<1>>)
    assert_receive {:uart_close, _}
    assert_receive {:DOWN, ^monitor, :process, ^port, :normal}
    send(owner, :stop)
  end

  test "returns UART worker startup failure without retaining a port" do
    fixture = :persistent_term.get({TestUART, :fixture})
    Agent.update(fixture, &Map.put(&1, :start_result, {:error, :unavailable}))

    assert {:error, :unavailable} = CircuitsUART.open("coordinator-001", @options, self())
    refute_receive {:uart_open, _, _, _}
  end

  test "owner death closes its UART" do
    owner =
      spawn(fn ->
        receive do
          :stop -> :ok
        end
      end)

    assert {:ok, port} = CircuitsUART.open("coordinator-001", @options, owner)
    assert_receive {:uart_open, uart, _, _}
    monitor = Process.monitor(port)
    send(owner, :stop)
    assert_receive {:uart_close, ^uart}
    assert_receive {:DOWN, ^monitor, :process, ^port, :normal}
  end

  test "UART process loss invalidates the adapter and notifies its owner" do
    assert {:ok, port} = CircuitsUART.open("coordinator-001", @options, self())
    assert_receive {:uart_open, uart, _, _}
    monitor = Process.monitor(port)

    Process.exit(uart, :kill)
    assert_receive {:zigbee_serial_down, ^port, :killed}
    assert_receive {:DOWN, ^monitor, :process, ^port, :normal}
    assert {:error, :closed} = CircuitsUART.write(port, <<1>>)
    assert :ok = CircuitsUART.close(port)
  end

  test "software flow control stays disabled and an explicit close releases the port" do
    options = Keyword.put(@options, :flow_control, :none)
    assert {:ok, port} = CircuitsUART.open("coordinator-001", options, self())
    assert_receive {:uart_open, uart, _, uart_options}
    assert uart_options[:flow_control] == :none
    assert :ok = CircuitsUART.close(port)
    assert_receive {:uart_close, ^uart}
    assert :ok = CircuitsUART.close(port)
  end

  test "the coordinator owner negotiates SYS_VERSION through the serial adapter" do
    {handle, uart} = negotiate()
    assert :ok = Wotex.Zigbee.close(handle)
    assert_released(uart)
  end

  @faults [
    {:error, "private UART diagnostic"},
    :malformed,
    {:fault, :raise},
    {:fault, :throw},
    {:fault, :exit}
  ]

  test "a close or stop failure is reported once and never leaves the owned UART running" do
    for phase <- [:close_result, :stop_result], fault <- [{:error, :eio} | @faults] do
      set(phase, fault)
      assert {:ok, port} = CircuitsUART.open("coordinator-001", @options, self())
      assert_receive {:uart_open, uart, _, _}
      monitor = Process.monitor(port)
      assert {:error, :serial_close_failed} = CircuitsUART.close(port)
      assert_receive {:DOWN, ^monitor, :process, ^port, :normal}
      assert_released(uart)
      assert :ok = CircuitsUART.close(port)
      refute_received {:uart_close, ^uart}
      set(phase, :ok)
    end
  end

  test "a failed close reaches the public owner as an unconfirmed cleanup" do
    set(:close_result, {:error, :eio})
    {handle, uart} = negotiate()

    assert {:error, %Wotex.Zigbee.Error{kind: :serial, operation: :close}} =
             Wotex.Zigbee.close(handle)

    assert_released(uart)
  end

  test "failed opens stop the private UART even when closing also fails" do
    for fault <- @faults do
      set(:open_result, fault)
      set(:close_result, {:fault, :throw})
      assert {:error, :serial_open_failed} = CircuitsUART.open("coordinator-001", @options, self())
      assert_receive {:uart_open, uart, _, _}
      assert_released(uart)
    end
  end

  test "enumeration faults after open cannot orphan the acquired worker" do
    for fault <- @faults do
      set(:ports, %{"/dev/cu.test" => @device})
      set(:ports_after_open, fault)

      assert {:error, :serial_enumeration_failed} =
               CircuitsUART.open("coordinator-001", @options, self())

      assert_receive {:uart_open, uart, _, _}
      assert_released(uart)
    end
  end

  test "enumeration and startup reject invalid driver returns before opening" do
    for fault <- @faults do
      set(:ports, fault)

      assert {:error, :serial_enumeration_failed} =
               CircuitsUART.open("coordinator-001", @options, self())

      set(:ports, %{"/dev/cu.test" => @device})
      set(:start_result, fault)
      assert {:error, :serial_open_failed} = CircuitsUART.open("coordinator-001", @options, self())
    end

    # A bad driver must never turn the caller into a privately owned UART.
    set(:start_result, {:ok, self()})
    assert {:error, :serial_open_failed} = CircuitsUART.open("coordinator-001", @options, self())
    refute_received {:uart_open, _, _, _}
    refute_received {:uart_close, _}
  end

  test "a malformed write result, exception or exit closes the port with a bounded reason" do
    for fault <- @faults do
      set(:write_result, fault)
      assert {:ok, port} = CircuitsUART.open("coordinator-001", @options, self())
      assert_receive {:uart_open, uart, _, _}
      ref = Process.monitor(port)
      assert {:error, :serial_write_failed} = CircuitsUART.write(port, <<1>>)
      assert_receive {:zigbee_serial_down, ^port, :serial_write_failed}
      assert_receive {:DOWN, ^ref, :process, ^port, :normal}
      assert_released(uart)
    end
  end

  test "the adapter validates options and owner before invoking the driver" do
    for id <- ["", :binary.copy("a", 129)] do
      assert {:error, :invalid_options} = CircuitsUART.open(id, @options, self())
    end

    assert {:error, :invalid_options} =
             CircuitsUART.open("coordinator-001", [hd(@options) | :bad], self())

    assert {:error, :invalid_options} =
             CircuitsUART.open("coordinator-001", @options ++ @options, self())

    assert {:error, :invalid_port} = CircuitsUART.close(:invalid)
    assert {:error, :invalid_port} = CircuitsUART.close(self())
    {owner, ref} = spawn_monitor(fn -> :ok end)
    assert_receive {:DOWN, ^ref, :process, ^owner, :normal}
    assert {:error, :invalid_options} = CircuitsUART.open("coordinator-001", @options, owner)
    refute_received {:uart_open, _, _, _}
  end

  defp set(key, value) do
    Agent.update(:persistent_term.get({TestUART, :fixture}), &Map.put(&1, key, value))
  end

  defp assert_released(uart) do
    assert_receive {:uart_close, ^uart}
    assert_receive {:uart_stop, ^uart}
    refute Process.alive?(uart)
    refute_received {:uart_close, ^uart}
    refute_received {:uart_stop, ^uart}
  end

  defp negotiate do
    {:ok, config} =
      Config.new(
        serial: CircuitsUART,
        device_id: "coordinator-001",
        expected_version: {2, 0, 3, 2, 0},
        serial_options: [vendor_id: 0x0451, product_id: 0x16A8, uart_module: TestUART]
      )

    assert {:ok, owner} = Owner.start(config)
    assert_receive {:uart_open, uart, "/dev/cu.test", _}
    assert_receive {:uart_write, ^uart, <<0xFE, 0, 0x21, 2, 0x23>>}

    adapter = Agent.get(uart, & &1.parent)
    send(adapter, {:circuits_uart, uart, <<0xFE, 5, 0x61, 2, 2, 0, 3, 2, 0, 0x65>>})

    assert {:ok, handle} = Owner.ready(owner, 1_000)
    {handle, uart}
  end
end
