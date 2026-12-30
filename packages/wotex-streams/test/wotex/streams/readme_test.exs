Code.require_file("../../support/secure_camera.exs", __DIR__)
Code.require_file("../../support/secure_camera_client.exs", __DIR__)

defmodule Wotex.Streams.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Streams.{SecureCamera, SecureCameraClient, SecureCameraPeer}

  @readme Path.expand("../../../README.md", __DIR__)

  test "the README reads one packet through a supervised session" do
    {_, binding} =
      ~r/```elixir\n(.*?)```/s
      |> Regex.scan(File.read!(@readme), capture: :all_but_first)
      |> List.flatten()
      |> Enum.reject(&(&1 =~ "def deps"))
      |> Enum.join("\n")
      |> Code.eval_string()

    assert {:error, %{"code" => "unsupported_profile"}} =
             binding[:start_camera].(binding[:supervisor], %{}, %{
               owner: self(),
               descriptor: binding[:descriptor],
               limits: binding[:limits]
             })

    identity = SecureCameraPeer.identity(<<192, 0, 2, 1>>)
    leaf = Base.encode16(:crypto.hash(:sha256, identity.cert), case: :lower)
    route = binding[:camera_route].(identity.ca, leaf, fn -> send(self(), :resolved) end)

    assert {:ok, _} =
             SecureCamera.install(
               SecureCamera.registration(),
               SecureCameraClient.descriptor(),
               SecureCameraClient.limits(),
               route
             )

    refute_received :resolved
    assert binding[:frame]["sequence"] == "1"
    assert binding[:frame]["source_ticks"] == "960"
    assert :ok = DynamicSupervisor.stop(binding[:supervisor])
  end
end
