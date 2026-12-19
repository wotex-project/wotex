defmodule Wotex.Routines.Check.ModelInterpreter do
  @moduledoc false

  @type selected :: %{path: binary(), sha256: binary(), pinned: boolean()}

  @spec select(keyword()) :: {:ok, selected() | nil} | {:error, binary()}
  def select(opts) do
    paths = Keyword.get_values(opts, :maude_path)
    pins = Keyword.get_values(opts, :maude_sha256)

    case {opts[:model_consumer], paths, pins} do
      {enabled, [], []} when enabled != true -> {:ok, nil}
      {true, [path], []} -> check(path, nil)
      {true, [path], [pin]} when is_binary(pin) -> check(path, pin)
      _ -> {:error, "model consumer requires one interpreter path and at most one pin"}
    end
  end

  defp check(path, pin) do
    with true <- is_binary(path) and String.valid?(path) and Path.type(path) == :absolute,
         {:ok, %{type: :regular, size: size}} when size > 0 <- File.stat(path),
         ^path <- System.find_executable(path) do
      digest =
        path
        |> File.stream!(65_536)
        |> Enum.reduce(:crypto.hash_init(:sha256), &:crypto.hash_update(&2, &1))
        |> :crypto.hash_final()
        |> Base.encode16(case: :lower)

      if is_nil(pin) or pin == digest do
        {:ok, %{path: path, sha256: digest, pinned: not is_nil(pin)}}
      else
        {:error, "interpreter SHA-256 mismatch"}
      end
    else
      _ -> {:error, "model consumer requires a readable absolute executable"}
    end
  rescue
    _ in [File.Error, ArgumentError] -> {:error, "could not inspect the interpreter"}
  end
end
