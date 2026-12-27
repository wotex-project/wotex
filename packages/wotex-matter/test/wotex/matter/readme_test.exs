defmodule Wotex.Matter.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Matter.OnboardingMaterial

  @readme Path.expand("../../../README.md", __DIR__)

  # A script answers in the controller program's own protocol. This checks the
  # calls and results shown in the README, not the Matter SDK.
  @host ~S'''
  #!/usr/bin/env elixir
  read = fn ->
    case IO.read(:stdio, :line) do
      line when is_binary(line) -> :json.decode(line)
      _ -> System.halt(0)
    end
  end

  write = fn frame -> IO.puts(:json.encode(Map.put(frame, "version", 1))) end
  value = %{"tag" => "anonymous", "type" => "i16", "value" => 2150}

  write.(%{
    "event" => "ready",
    "backend" => "matter-native",
    "revision" => "250a9e6c50ee2068107f3c4808b680f5f2925415"
  })

  address = &Map.take(&1, ["fabric_id", "node_id", "endpoint", "cluster", "member"])
  session = read.()["session_generation"]

  loop = fn loop, subscription ->
    request = read.()
    parameters = request["parameters"]
    reply = &write.(%{"id" => request["id"], "ok" => true, "result" => &1})
    if request["operation"], do: File.write!(LOG, request["operation"] <> "\n", [:append])

    case request["operation"] do
      nil ->
        loop.(loop, subscription)

      "open" ->
        fields = ["lifecycle", "fabric_id", "controller_node_id", "vendor_id"]
        reply.(Map.take(parameters, fields))
        loop.(loop, subscription)

      "commission_on_network" ->
        reply.(%{"node_id" => 3, "fabric_id" => 1, "case" => "established"})
        loop.(loop, subscription)

      "read" ->
        reply.(%{"path" => address.(parameters), "value" => value, "data_version" => 7})
        loop.(loop, subscription)

      "write" ->
        reply.(%{"path" => address.(parameters), "status" => 0})
        loop.(loop, subscription)

      "subscribe" ->
        id = parameters["subscription_id"]
        intervals = %{"min_interval_s" => 1, "max_interval_s" => 60, "sdk_subscription_id" => 73}
        reply.(Map.merge(intervals, %{"subscription_id" => id, "generation" => 1}))
        [path] = parameters["paths"]
        report = %{"path" => path, "data_version" => 7, "initial" => true, "report_id" => 1}

        write.(%{
          "event" => "subscription_report",
          "session_generation" => session,
          "subscription_id" => id,
          "generation" => 1,
          "report_sequence" => 1,
          "kind" => "attribute",
          "value" => value,
          "metadata" => Map.merge(report, intervals)
        })

        loop.(loop, id)

      "unsubscribe" ->
        write.(%{
          "event" => "stream_retired",
          "session_generation" => session,
          "subscription_id" => subscription,
          "generation" => 1,
          "last_report_sequence" => 1
        })

        reply.(:null)
        loop.(loop, subscription)

      "open_window" ->
        reply.(%{
          "node_id" => 3,
          "setup_pin" => 20_202_021,
          "discriminator" => 1234,
          "manual_code" => "34970112332",
          "qr_code" => "MT:Y.K9042C00KA0648G00",
          "expires_in_s" => 300
        })

        loop.(loop, subscription)

      "close" ->
        reply.(:null)
    end
  end

  loop.(loop, nil)
  '''

  # The software lane mounts the source tree read-only. The fake controller
  # needs a writable directory for its executable, log and store.
  setup do
    name = "matter-readme-#{System.pid()}-#{System.unique_integer([:positive])}"
    directory = Path.join(System.tmp_dir!(), name)
    File.mkdir!(directory)
    on_exit(fn -> File.rm_rf!(directory) end)
    {:ok, tmp_dir: directory}
  end

  test "the README examples add, read, write, follow and share a device", %{tmp_dir: directory} do
    log = Path.join(directory, "operations")
    executable = Path.join(directory, "host")
    trust = Path.join(directory, "paa")
    File.mkdir!(trust)
    File.write!(executable, String.replace(@host, "LOG", inspect(log)))
    File.chmod!(executable, 0o700)

    {_, binding} =
      examples()
      |> String.replace("/var/lib/example-matter/controller-1", Path.join(directory, "store"))
      |> String.replace("/etc/example-matter/paa", trust)
      |> String.replace(~r/^receive/m, "followed = receive")
      |> Code.eval_string(host: %{path: executable, sha256: digest(executable)})

    assert binding[:report].value.value == 2150
    assert binding[:followed].value == 2150
    assert %OnboardingMaterial{setup_pin: 20_202_021} = binding[:material]
    refute inspect(binding[:material]) =~ "20202021"

    assert String.split(File.read!(log)) ==
             ~w(open commission_on_network read write subscribe unsubscribe open_window close)
  end

  defp examples do
    ~r/```elixir\n(.*?)```/s
    |> Regex.scan(File.read!(@readme), capture: :all_but_first)
    |> List.flatten()
    |> Enum.reject(&(&1 =~ "def deps"))
    |> Enum.join("\n")
  end

  defp digest(path), do: Base.encode16(:crypto.hash(:sha256, File.read!(path)), case: :lower)
end
