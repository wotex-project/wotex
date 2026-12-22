defmodule Wotex.Runtime.Implementation.Plan do
  @moduledoc """
  An implementation that may be used, with its configuration and instance.

  `new/4` calls your validator for the configuration once. The validator must only look at the
  data and return a result; if it crashes, you get a normal error.

  Creating a plan starts nothing.
  """
  alias Wotex.Runtime.Implementation.{Admission, Error, Grammar, InstanceKey, JSON}

  @observation ~w(instance_key plan_sha256 artifact entrypoint closure_sha256 deployment_evidence_sha256 enforcement)a

  @derive {Inspect, except: [:configuration]}
  @type t :: %__MODULE__{
          admission: Admission.t(),
          configuration: map(),
          configuration_sha256: String.t(),
          instance_key: InstanceKey.t(),
          sha256: String.t()
        }
  defstruct [:admission, :configuration, :configuration_sha256, :instance_key, :sha256]

  @doc "Binds admitted configuration to the exact consumer scope and generation."
  @spec new(term(), term(), term(), term()) :: {:ok, t()} | {:error, Error.t()}
  def new(admission, configuration, instance_key, validator) do
    with :ok <- Admission.validate(admission),
         true <-
           InstanceKey.valid?(instance_key) and
             instance_key.consumer_scope == admission.value["scope"],
         true <- is_map(configuration) and not is_struct(configuration),
         {:ok, digest} <- JSON.digest(configuration),
         :ok <-
           validate_schema(
             validator,
             configuration,
             admission.descriptor.value["configuration_schema"]
           ) do
      plan = %__MODULE__{
        admission: admission,
        configuration: configuration,
        configuration_sha256: digest,
        instance_key: instance_key
      }

      {:ok, %{plan | sha256: identity(plan)}}
    else
      {:error, %Error{}} = error -> error
      _ -> {:error, Error.new(:invalid_configuration, :construction, %{})}
    end
  end

  @doc """
  Compares an independently verified native deployment with the current plan.

  Call immediately before acquiring native resources. Supply fresh
  `Wotex.Runtime.Implementation.Inputs` and a map with exactly these keys.

  * `:instance_key` and `:plan_sha256` come from the owner's chosen generation.
  * `:artifact` and `:entrypoint` identify the observed payload and its
    verified executable relative to the payload root.
  * `:closure_sha256` and `:deployment_evidence_sha256` identify the verified
    loader and dependencies and the immutable deployment evidence.
  * `:enforcement` is the complete installed enforcement record.

  The binding must obtain these values from its trusted owner and verifier
  and preserve custody through execution. This function checks agreement.
  It performs no I/O, grants no authority and starts no process.
  """
  @spec revalidate_native(term(), term(), term()) :: :ok | {:error, Error.t()}
  def revalidate_native(plan, inputs, observed) do
    with :ok <- validate(plan),
         :ok <- Admission.revalidate(plan.admission, inputs),
         :ok <- native_owner(plan, observed) do
      deployment(plan.admission, inputs, observed)
    end
  end

  defp native_owner(plan, observed) do
    cond do
      is_nil(plan.admission.descriptor.value["artifact"]) ->
        refuse(:incompatible_binding)

      not Grammar.closed?(observed, @observation) ->
        refuse(:invalid_admission_inputs)

      not InstanceKey.valid?(observed.instance_key) or
        observed.instance_key.consumer_scope != plan.instance_key.consumer_scope or
          observed.instance_key.instance_id != plan.instance_key.instance_id ->
        refuse(:invalid_instance)

      observed.instance_key.generation != plan.instance_key.generation ->
        refuse(:stale_generation)

      observed.plan_sha256 != plan.sha256 ->
        refuse(:identity_mismatch)

      true ->
        :ok
    end
  end

  defp deployment(admission, inputs, observed) do
    descriptor = admission.descriptor.value
    receipt = inputs.verification.value
    registered = admission.registration.value["enforcement"]

    cond do
      observed.artifact != descriptor["artifact"] or
        observed.entrypoint != descriptor["entrypoint"] or
          observed.closure_sha256 != receipt["closure_sha256"] ->
        refuse(:artifact_unverified)

      observed.deployment_evidence_sha256 != receipt["deployment_evidence_sha256"] ->
        refuse(:deployment_mutable)

      observed.enforcement != registered or
          not Grammar.subset?(
            registered["guarantees"],
            inputs.policy.value["enforcement"]["guarantees"]
          ) ->
        refuse(:enforcement_unavailable)

      true ->
        :ok
    end
  end

  defp refuse(code), do: {:error, Error.new(code, :execution, %{})}

  @doc false
  @spec validate(term()) :: :ok | {:error, Error.t()}
  def validate(%__MODULE__{} = plan) do
    with true <-
           Map.keys(Map.from_struct(plan)) |> Enum.sort() ==
             Enum.sort([:admission, :configuration, :configuration_sha256, :instance_key, :sha256]),
         :ok <- Admission.validate(plan.admission),
         true <-
           InstanceKey.valid?(plan.instance_key) and
             plan.instance_key.consumer_scope == plan.admission.value["scope"],
         true <- is_map(plan.configuration) and not is_struct(plan.configuration),
         {:ok, digest} <- JSON.digest(plan.configuration),
         true <- digest == plan.configuration_sha256 and identity(plan) == plan.sha256 do
      :ok
    else
      _ -> {:error, Error.new(:invalid_configuration, :construction, %{})}
    end
  end

  def validate(_), do: {:error, Error.new(:invalid_configuration, :construction, %{})}

  defp identity(plan) do
    {:ok, digest} =
      JSON.digest(%{
        "admission_sha256" => plan.admission.sha256,
        "configuration_sha256" => plan.configuration_sha256,
        "consumer_scope" => plan.instance_key.consumer_scope,
        "instance_id" => plan.instance_key.instance_id,
        "generation" => plan.instance_key.generation
      })

    digest
  end

  defp validate_schema(validator, config, schema) when is_function(validator, 2) do
    if validator.(config, schema) == :ok, do: :ok, else: {:error, :invalid_configuration}
  rescue
    _ -> {:error, :invalid_configuration}
  catch
    _, _ -> {:error, :invalid_configuration}
  end

  defp validate_schema(_, _, _), do: {:error, :invalid_configuration}
end
