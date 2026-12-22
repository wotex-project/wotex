defmodule Wotex.Conformance.Environment do
  @moduledoc """
  Describes the computer that ran the tests, for in the report.

  Give a map with, for example, the versions of Elixir and the operating system. It has at most 8
  levels, 128 values and 1,024 bytes for each text.

  Reports are often public. Keys with names such as "password" or "token" are refused, but a secret
  under another name is not recognised. Only add what everyone may see.

  These are not the environment variables of the tested program. Set those in
  `Wotex.Conformance.Target.External`.
  """

  alias Wotex.Conformance.{Error, Value}

  @sensitive_key ~r/(^|[_-])(password|passwd|secret|token|credential|api[_-]?key|private[_-]?key)($|[_-])/iu

  @doc "Validates report environment metadata and rejects keys that imply secrets."
  @spec validate(term()) :: {:ok, map()} | {:error, Error.t()}
  def validate(environment) do
    with {:ok, environment} <- Value.string_key_map(environment, "environment"),
         {:ok, _} <-
           Value.validate(environment,
             max_depth: 8,
             max_nodes: 128,
             max_string_bytes: 1_024
           ),
         :ok <- reject_sensitive_keys(environment, []) do
      {:ok, environment}
    end
  end

  defp reject_sensitive_keys(value, path) when is_map(value) do
    Enum.reduce_while(value, :ok, fn {key, entry}, :ok ->
      if Regex.match?(@sensitive_key, key) do
        {:halt,
         {:error,
          Error.new(
            :sensitive_environment_key,
            :environment,
            "environment contains a sensitive key",
            path: Enum.reverse([key | path])
          )}}
      else
        case reject_sensitive_keys(entry, [key | path]) do
          :ok -> {:cont, :ok}
          {:error, error} -> {:halt, {:error, error}}
        end
      end
    end)
  end

  defp reject_sensitive_keys(value, path) when is_list(value) do
    value
    |> Enum.with_index()
    |> Enum.reduce_while(:ok, fn {entry, index}, :ok ->
      case reject_sensitive_keys(entry, [index | path]) do
        :ok -> {:cont, :ok}
        {:error, error} -> {:halt, {:error, error}}
      end
    end)
  end

  defp reject_sensitive_keys(_, _), do: :ok
end
