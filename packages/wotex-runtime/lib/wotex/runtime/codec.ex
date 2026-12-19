defmodule Wotex.Runtime.Codec do
  @moduledoc """
  Explicit bounded decoding into inert, implementation-correlated values.

  The caller supplies an executor; descriptors never select a module. Validation
  precedes exactly one callback. Optional descriptor and instance identities
  on executor refusals must match the admitted call. No retry, fallback or
  child startup is implicit.
  """
  alias Wotex.Runtime.Codec.{Call, Grammar, Result}
  alias Wotex.Runtime.Implementation.Error

  @doc "Admits bytes and metadata, calls the supplied executor once and revalidates its result."
  @spec decode(term(), term(), term(), term(), term()) :: {:ok, Result.t()} | {:error, Error.t()}
  def decode(plan, input, metadata, context, executor) do
    with {:ok, call} <- Call.new(plan, context),
         :ok <- payload(input, metadata),
         {:ok, result} <- execute(executor, input, metadata, call),
         :ok <- result(result, call) do
      {:ok, result}
    end
  end

  @doc """
  Checks an executor's Call, input bytes and flat metadata before handing them off.

  Use this at the caller boundary before sending a request to an owner or
  starting work. This pure check never invokes the executor or a consumer
  callback. The owner must separately match its Plan and revalidate current
  admission, clocks and budgets before dispatch and reply acceptance.
  """
  @spec validate_request(term(), term(), term()) :: :ok | {:error, Error.t()}
  def validate_request(input, metadata, call) do
    with :ok <- Call.validate(call), do: payload(input, metadata)
  end

  defp payload(input, metadata) do
    cond do
      not is_binary(input) or byte_size(input) > 65_536 -> failure(:invalid_input, :admission)
      not Grammar.flat?(metadata) -> failure(:invalid_metadata, :admission)
      true -> :ok
    end
  end

  defp result(result, call) do
    case Result.validate(result, call) do
      :ok -> :ok
      {:error, %Error{code: :correlation_failed}} = error -> error
      _ -> failure(:protocol_fault, :output)
    end
  end

  defp execute({module, config}, input, metadata, call) when is_atom(module) do
    try do
      case module.decode(input, metadata, call, config) do
        {:ok, %Result{} = result} ->
          {:ok, result}

        {:error, %Error{} = error} ->
          refusal(error, call)

        _ ->
          failure(:protocol_fault, :decode)
      end
    rescue
      _ -> failure(:codec_unavailable, :decode)
    catch
      _, _ -> failure(:codec_unavailable, :decode)
    end
  end

  defp execute(_, _, _, _), do: failure(:protocol_fault, :admission)

  defp refusal(error, call) do
    cond do
      not Error.valid?(error) ->
        failure(:protocol_fault, :decode)

      error.descriptor_sha256 not in [nil, call.plan.admission.descriptor.sha256] or
          error.instance_key not in [nil, call.plan.instance_key] ->
        failure(:correlation_failed, :output)

      true ->
        {:error, error}
    end
  end

  defp failure(code, phase), do: {:error, Error.new(code, phase, %{})}
end
