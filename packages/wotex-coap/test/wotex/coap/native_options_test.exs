defmodule Wotex.CoAP.NativeOptionsTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.CoAP.{Error, Security}
  alias Wotex.CoAP.Native.Options

  @largest 1_048_576
  @smallest 32_768

  describe "config/1" do
    test "names the first setting that is wrong" do
      {:ok, security} =
        Security.new(%{
          mode: :oscore,
          master_secret: <<0::128>>,
          master_salt: <<>>,
          sender_id: <<>>,
          recipient_id: <<1>>,
          context_store: "/private/var/lib/wotex-oscore"
        })

      valid = [host: "127.0.0.1", security: security]

      for {options, code} <- [
            {[unknown: 1], :invalid_options},
            {[host: "::1", host: "::1"], :invalid_options},
            {:not_a_list, :invalid_options},
            {[], :invalid_host},
            {[host: "device.example"], :invalid_host},
            {[host: "127.0.0.1\0"], :invalid_host},
            {[host: <<255>>], :invalid_host},
            {[host: "127.0.0.1", port: 0], :invalid_port},
            {[host: "127.0.0.1", timeout: 60_001], :invalid_timeout},
            {[host: "127.0.0.1", owner: :someone], :invalid_owner},
            {[host: "127.0.0.1", owner: ended_process()], :invalid_owner},
            {[host: "127.0.0.1", security: :oscore], :unsupported_security},
            {valid, :unsupported_native_backend}
          ] do
        assert {:error, %Error{code: ^code}} = Options.config(options)
      end
    end
  end

  describe "requests" do
    test "a payload is replaced by the ID of the body" do
      request = %{method: :put, path: "/value", confirmable: true, payload: "21.5"}

      assert Options.request_parameters(request, "7") ==
               {:ok, %{method: :put, path: "/value", confirmable: true, body_id: "7"}}

      assert Options.request_parameters(Map.delete(request, :payload), "7") ==
               {:ok, %{method: :put, path: "/value", confirmable: true}}

      assert Options.valid_request(request, 1, 1_000) == :ok
    end

    test "unknown fields and payloads that are too large are refused" do
      request = %{method: :post, path: "/value", confirmable: true}
      largest = :binary.copy("x", @largest)

      assert Options.valid_request(Map.put(request, :payload, largest), 1, 1_000) == :ok

      for refused <- [
            Map.put(request, :payload, largest <> "x"),
            Map.put(request, :payload, 21.5),
            Map.put(request, :token, "a"),
            %{request | method: :fetch},
            Map.delete(request, :confirmable)
          ] do
        assert {:error, %Error{code: :invalid_request}} =
                 Options.valid_request(refused, 1, 1_000)
      end
    end

    test "only GET leaves the device as it is" do
      refute Options.mutating?(%{method: :get})
      for method <- [:post, :put, :delete], do: assert(Options.mutating?(%{method: method}))
      refute Options.mutating?(nil)
    end

    test "the answer limit stays inside one part and the largest body" do
      request = %{method: :get, path: "/value"}

      assert Options.request_options([]) == {:ok, @largest}
      assert Options.bounded_call(request) == {:ok, request, @largest}
      assert Options.bounded_call(nil) == :error

      for size <- [@smallest, @largest] do
        assert Options.request_options(max_body_size: size) == {:ok, size}
        assert Options.bounded_call({request, size}) == {:ok, request, size}
      end

      for size <- [@smallest - 1, @largest + 1, 40_000.0] do
        assert {:error, %Error{code: :invalid_request}} =
                 Options.request_options(max_body_size: size)

        assert Options.bounded_call({request, size}) == :error
      end
    end
  end

  describe "observation/3" do
    test "adds the defaults" do
      assert Options.observation("/value", self(), []) ==
               {:ok,
                %{
                  parameters: %{
                    path: "/value",
                    confirmable: true,
                    observation_kind: :property,
                    renew: true
                  },
                  receiver: self(),
                  max_queue_length: 1000
                }}
    end

    test "keeps what the caller chose" do
      options = [
        renew: false,
        confirmable: false,
        observation_kind: :event,
        max_queue_length: 1,
        accept: 65_535
      ]

      assert {:ok, %{parameters: parameters, max_queue_length: 1}} =
               Options.observation("/value", self(), options)

      assert parameters == %{
               path: "/value",
               renew: false,
               confirmable: false,
               observation_kind: :event,
               accept: 65_535
             }

      assert {:ok, %{parameters: parameters}} =
               Options.observation("/value", self(), accept: nil)

      refute is_map_key(parameters, :accept)
    end

    test "refuses wrong options, paths and receivers" do
      wrong = [
        [renew: nil],
        [confirmable: 1],
        [observation_kind: :action],
        [max_queue_length: 0],
        [max_queue_length: 10_001],
        [max_queue_length: nil],
        [accept: -1],
        [accept: 65_536],
        [accept: "0"],
        [renew: true, renew: true],
        [unknown: 1],
        [:renew],
        :none
      ]

      for options <- wrong do
        assert {:error, %Error{code: :invalid_observation_options}} =
                 Options.observation("/value", self(), options)
      end

      for {path, receiver} <- [
            {"/value\0", self()},
            {<<255>>, self()},
            {"/value", ended_process()},
            {"/value", nil}
          ] do
        assert {:error, %Error{code: :invalid_observation_options}} =
                 Options.observation(path, receiver, [])
      end
    end
  end

  defp ended_process do
    {pid, monitor} = spawn_monitor(fn -> :ok end)
    assert_receive {:DOWN, ^monitor, :process, ^pid, _}
    pid
  end
end
