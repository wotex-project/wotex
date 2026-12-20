defmodule Wotex.Runtime.AdmissionPassivityTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Runtime.Implementation.{Admission, Descriptor, Error, Plan}
  alias Wotex.Runtime.TestSupport.ImplementationFactory, as: F

  @canary "private-configuration-canary"
  @observed [
    {Code, :ensure_loaded, 1},
    {System, :get_env, 1},
    {System, :get_env, 2},
    {Application, :get_env, 3},
    {:file, :open, 2},
    {:file, :read_file, 1},
    {:erlang, :open_port, 2},
    {:telemetry, :execute, 3}
  ]

  test "publisher hints remain data and neither successful nor refused admission starts work" do
    hints = %{"module" => "Unknown", "environment" => "UNKNOWN", "path" => "bin/host"}
    template = Map.put(F.native_map(), "extensions", %{"consumer:request" => hints})
    descriptor = F.descriptor(template)
    inputs = F.inputs(descriptor)
    valid = Jason.encode!(template)

    invalid =
      for field <- ~w(module environment entrypoint_hint trust verification),
          do: Jason.encode!(Map.put(template, field, @canary))

    owner = self()
    session = :trace.session_create(__MODULE__, owner, [])
    worker = spawn_link(fn -> exercise(owner, inputs, valid, invalid) end)
    monitor = Process.monitor(worker)

    try do
      for {module, _, _} = mfa <- @observed do
        Code.ensure_loaded!(module)
        1 = :trace.function(session, mfa, true, [])
      end

      1 = :trace.process(session, worker, true, [:call, :procs])
      send(worker, :begin)
      assert_receive {:complete, ^worker, plan, failures}, 5_000
      assert plan.admission.descriptor == descriptor
      refute inspect(plan, limit: :infinity) =~ @canary

      for error <- failures do
        assert %Error{} = error
        refute :erlang.term_to_binary(error) =~ @canary
      end

      barrier(session, worker)

      assert_received {:trace, ^worker, :call,
                       {:telemetry, :execute, [[:admission_test], %{}, %{}]}}

      refute_received {:trace, ^worker, :call, _}
      refute_received {:trace, ^worker, :spawn, _, _}
    after
      send(worker, :stop)
      :trace.session_destroy(session)
      assert_receive {:DOWN, ^monitor, :process, ^worker, :normal}, 5_000
    end
  end

  defp exercise(owner, inputs, valid, invalid) do
    receive do
      :begin -> :ok
      :stop -> exit(:normal)
    end

    failures =
      Enum.map(invalid, fn source ->
        {:error, %Error{phase: :parse} = error} = Descriptor.decode(source)
        error
      end)

    {:ok, descriptor} = Descriptor.decode(valid)
    {:ok, admission} = Admission.new(descriptor, inputs)
    :ok = Admission.revalidate(admission, inputs)
    config = %{"marker" => @canary}
    {:ok, plan} = Plan.new(admission, config, F.key(), fn _, _ -> :ok end)
    {:error, failure} = Plan.new(admission, config, F.key(), fn _, _ -> raise @canary end)
    # A positive control distinguishes silence from an inactive call trace.
    :telemetry.execute([:admission_test], %{}, %{})
    send(owner, {:complete, self(), plan, [failure | failures]})

    receive do
      :stop -> :ok
    end
  end

  defp barrier(session, worker) do
    ref = :trace.delivered(session, worker)
    assert_receive {:trace_delivered, ^worker, ^ref}, 5_000
  end
end
