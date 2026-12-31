Code.require_file("../../../bin/support/reference_services.exs", __DIR__)

defmodule Wotex.Lab.ReferenceServicesBrokerTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Lab.Check.ReferenceServices
  alias Wotex.Lab.Test.{ChildEnvironment, MqttBroker}

  @child ~S"""
  ExUnit.start(autorun: false)

  defmodule InterruptedBrokerTest do
    @moduledoc false

    use ExUnit.Case

    test "halt after readiness, before any exit hook" do
      broker = Wotex.Lab.Test.MqttBroker.start()
      IO.puts("ready:" <> broker.container)
      System.halt(7)
    end
  end

  ExUnit.run()
  System.halt(1)
  """
  @root "WOTEX_LAB_REFERENCE_SERVICES"
  @label ~s({{index .Config.Labels "wotex-lab-reference"}})
  @volumes ~s({{range .Mounts}}{{if eq .Type "volume"}}{{println .Name}}{{end}}{{end}})

  @tag :broker
  @tag capture_log: true
  @tag :tmp_dir
  @tag timeout: 90_000
  test "an interrupted child loses its disposable broker, volumes and configuration only", %{
    tmp_dir: work
  } do
    neighbour = MqttBroker.start()

    assert_raise RuntimeError, ~r/outlived its test suite and was removed/, fn ->
      ReferenceServices.run!(work, %{"WOTEX_LAB_BROKER" => "1"}, &docker!/1, fn env ->
        root = env[@root]
        id = interrupt!(root)
        owner = Path.basename(root)
        assert inspect!(id, @label) == owner
        refute inspect!(neighbour.container, @label) == owner
        assert [_] = Path.wildcard(Path.join(root, "*/mosquitto.conf"))

        volumes = String.split(inspect!(id, @volumes))
        assert volumes != []
        assert Enum.all?(volumes, &Regex.match?(~r/\A[0-9a-f]{64}\z/, &1))
        send(self(), {:interrupted, root, id, volumes})
        %{status: 7, outcome: "exit"}
      end)
    end

    assert_received {:interrupted, root, id, volumes}
    refute File.exists?(root)
    assert docker!(["ps", "--all", "--quiet", "--no-trunc", "--filter", "id=" <> id]) == ""

    for volume <- volumes do
      assert docker!(["volume", "ls", "--quiet", "--filter", "name=" <> volume]) == ""
    end

    assert :ok = MqttBroker.publish(neighbour, neighbour.prefix <> "/control", "available")
  end

  defp interrupt!(root) do
    ebin =
      MqttBroker
      |> :code.which()
      |> List.to_string()
      |> Path.dirname()

    {output, status} =
      System.cmd("elixir", ["--erl", "+S 2:2", "-pa", ebin, "-e", @child],
        env: [{@root, root} | ChildEnvironment.scrubbed()],
        stderr_to_stdout: true
      )

    assert status == 7, output
    assert [_, id] = Regex.run(~r/ready:([a-f0-9]{64})\n/, output)
    id
  end

  defp inspect!(id, format) do
    docker!(["inspect", "--type", "container", "--format", format, id])
    |> String.trim()
  end

  defp docker!(args) do
    {output, status} =
      System.cmd("docker", args, env: ChildEnvironment.scrubbed(), stderr_to_stdout: true)

    assert status == 0, output
    output
  end
end
