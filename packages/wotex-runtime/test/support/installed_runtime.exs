defmodule InstalledRuntime do
  @moduledoc false

  alias Wotex.Runtime.{Codec, Context}
  alias Wotex.Runtime.Codec.{Beam, JSON}

  alias Wotex.Runtime.Implementation.{
    Admission,
    Descriptor,
    Inputs,
    InstanceKey,
    Plan,
    Policy,
    Registration,
    Trust
  }

  @scope "archive.consumer"
  @target "consumer.beam"
  @schema ~s({"additionalProperties":false,"type":"object"})
  @contract_sha256 "2ad13a796e4ac0c79f8e4fb82415722b288c22b3eec46810a221eace03933aec"
  @limits %{
    "startup_ms" => 0,
    "request_ms" => 1000,
    "shutdown_ms" => 1000,
    "inflight" => 1,
    "queued" => 0,
    "frame_bytes" => 0,
    "queue_bytes" => 0,
    "stderr_bytes" => 0,
    "memory_bytes" => 0
  }

  # Bind the two installed library inventories independently of the descriptor.
  # This is a local consumer pin, without a signature or native deployment claim.
  @spec deployment() :: map()
  def deployment do
    files =
      for app <- [:wotex, :wotex_runtime],
          module <- Enum.sort(Application.spec(app, :modules)) do
        directory = Path.expand("_build/test/lib/#{app}/ebin")
        path = Path.join(directory, "#{module}.beam")
        ^path = Path.expand(to_string(:code.which(module)))
        [Atom.to_string(module), digest(File.read!(path))]
      end

    %{"kind" => "beam_release", "identity" => digest(:json.encode(files))}
  end

  @spec install(map(), String.t()) :: map()
  def install(deployment, id \\ "consumer.json") do
    api = %{"id" => "wotex.codec", "version" => "1.0.0"}
    binding = %{"id" => "beam-codec", "version" => "1.0.0"}
    contract = %{"id" => "consumer.json", "version" => "1.0.0", "sha256" => @contract_sha256}

    common = %{
      "id" => id,
      "kind" => "codec",
      "configuration_schema" => schema(),
      "support" => [],
      "requires" => [],
      "permissions" => [],
      "limits" => @limits,
      "state" => %{
        "scope" => "stateless",
        "continuity" => "none",
        "update_mode" => "message_boundary",
        "format" => nil
      }
    }

    register(deployment, common, api, binding, contract)
  end

  @spec store(map(), String.t()) :: map()
  def store(deployment, format \\ "local.store.1") do
    cell = %{
      "direction" => "consumed",
      "operation" => "readproperty",
      "scheme" => "local",
      "media_type" => "application/json",
      "security_scheme" => "nosec"
    }

    permission = %{
      "kind" => "store",
      "resource" => "local.readings",
      "operations" => ["read", "write"]
    }

    common = %{
      "id" => "consumer.store",
      "kind" => "beam_adapter",
      "configuration_schema" => schema(),
      "support" =>
        Enum.map(~w(readproperty writeproperty invokeaction), &Map.put(cell, "operation", &1)),
      "requires" => [],
      "permissions" => [permission],
      "limits" => Map.put(@limits, "startup_ms", 1000),
      "state" => %{
        "scope" => "consumer_instance",
        "continuity" => "explicit_loss",
        "update_mode" => "stop_reopen",
        "format" => format
      }
    }

    api = %{"id" => "consumer.property", "version" => "1.0.0"}
    binding = %{"id" => "consumer.store", "version" => "1.0.0"}
    register(deployment, common, api, binding, nil)
  end

  @spec notifications(map()) :: map()
  def notifications(deployment) do
    support =
      for op <- ["observeproperty", "unobserveproperty"] do
        %{
          "direction" => "consumed",
          "operation" => op,
          "scheme" => "local",
          "media_type" => "application/octet-stream",
          "security_scheme" => "nosec"
        }
      end

    permission = %{
      "kind" => "service",
      "resource" => "local.readings",
      "operations" => ["listen", "release"]
    }

    common = %{
      "id" => "consumer.notifications",
      "kind" => "beam_adapter",
      "configuration_schema" => schema(),
      "support" => support,
      "requires" => [],
      "permissions" => [permission],
      "limits" => %{
        @limits
        | "startup_ms" => 1000,
          "frame_bytes" => 2,
          "queue_bytes" => 2
      },
      "state" => %{
        "scope" => "consumer_instance",
        "continuity" => "explicit_loss",
        "update_mode" => "stop_reopen",
        "format" => nil
      }
    }

    api = %{"id" => "consumer.property", "version" => "1.0.0"}
    binding = %{"id" => "consumer.notifications", "version" => "1.0.0"}
    register(deployment, common, api, binding, nil)
  end

  defp register(deployment, common, api, binding, contract) do
    id = common["id"]
    enforcement = %{"id" => "consumer.local", "trust" => "trusted", "guarantees" => ["deadline"]}

    descriptor_bytes =
      Map.merge(common, %{
        "schema" => "wotex.implementation@1",
        "version" => "1.0.0",
        "api" => api,
        "binding" => binding,
        "artifact" => nil,
        "entrypoint" => nil,
        "extensions" => %{}
      })
      |> :json.encode(&encode/2)
      |> IO.iodata_to_binary()

    {:ok, descriptor} = Descriptor.decode(descriptor_bytes)
    identity = %{"deployment" => deployment, "descriptor_sha256" => descriptor.sha256}

    {:ok, registration} =
      common
      |> Map.merge(identity)
      |> Map.merge(%{
        "schema" => "wotex.implementation-registration@1",
        "apis" => [api],
        "bindings" => [binding],
        "enforcement" => enforcement,
        "codec_contract" => contract
      })
      |> Registration.new()

    decision = Map.merge(identity, %{"scope" => @scope, "valid_until_ms" => nil})

    {:ok, trust} =
      Trust.new(
        Map.merge(decision, %{
          "schema" => "wotex.implementation-trust@1",
          "mode" => "local_pin",
          "update" => nil,
          "approval_id" => "consumer.release",
          "revision" => "trust.1"
        })
      )

    {:ok, policy} =
      Policy.new(
        Map.merge(decision, %{
          "schema" => "wotex.implementation-policy@1",
          "target" => @target,
          "grants" => common["permissions"],
          "limits" => common["limits"],
          "enforcement" => enforcement,
          "security_status" => "allowed",
          "security_revision" => "review.1",
          "revision" => "policy.1"
        })
      )

    {:ok, inputs} =
      Inputs.new(%{
        registrations: %{id => registration},
        verification: nil,
        trust: trust,
        policy: policy,
        target: @target,
        apis: [api],
        bindings: [binding],
        now_ms: 100,
        scope: @scope
      })

    %{descriptor: descriptor, inputs: inputs, contract: contract}
  end

  @spec plan(map(), pos_integer(), String.t()) :: Plan.t()
  def plan(host, generation, id \\ "reader") do
    {:ok, admission} = Admission.new(host.descriptor, host.inputs)
    {:ok, key} = InstanceKey.new(%{consumer_scope: @scope, instance_id: id, generation: generation})
    {:ok, plan} = Plan.new(admission, %{}, key, &validate/2)
    plan
  end

  @spec decode(map(), Plan.t(), pid(), String.t(), binary(), (-> Inputs.t())) ::
          {:ok, Codec.Result.t()} | {:error, Wotex.Runtime.Implementation.Error.t()}
  def decode(host, plan, supervisor, request_id, input, current_inputs) do
    config = %{
      decoder: JSON,
      contract: host.contract,
      task_supervisor: supervisor,
      now: fn -> System.monotonic_time(:millisecond) end,
      current_inputs: current_inputs
    }

    context =
      Context.new!(request_id: request_id, deadline: System.monotonic_time(:millisecond) + 1_000)

    Codec.decode(plan, input, %{}, context, {Beam, config})
  end

  defp validate(config, schema) do
    if config == %{} and schema == schema(), do: :ok, else: {:error, :schema_mismatch}
  end

  defp encode(nil, _), do: "null"
  defp encode(value, recurse), do: :json.encode_value(value, recurse)

  defp schema, do: %{"id" => "consumer.empty", "sha256" => digest(@schema)}
  defp digest(data), do: :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)
end
