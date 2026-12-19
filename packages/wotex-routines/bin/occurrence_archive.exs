defmodule Wotex.Routines.Check.OccurrenceArchive do
  @moduledoc false

  @outer ~w(CHECKSUM VERSION contents.tar.gz metadata.config)c

  # A local development input may still be inspected by the caller without
  # a pin. Never fall back to it after a failed pinned selection.
  @spec select(keyword()) :: {:ok, nil | map()} | {:error, String.t()}
  def select(opts) do
    case {Keyword.get_values(opts, :occurrence_archive),
          Keyword.get_values(opts, :occurrence_sha256)} do
      {[], []} -> {:ok, nil}
      {[path], []} -> read(path, nil)
      {[path], [pin]} when is_binary(pin) -> read(path, pin)
      _ -> {:error, "supply one occurrence archive and at most one matching SHA-256"}
    end
  end

  defp read(path, pin) do
    with true <- is_nil(pin) or Path.type(path) == :absolute,
         true <- File.regular?(path),
         {:ok, bytes} <- File.read(path),
         digest = Base.encode16(:crypto.hash(:sha256, bytes), case: :lower),
         true <- is_nil(pin) or pin == digest do
      verify(bytes, digest, not is_nil(pin))
    else
      _ ->
        {:error, "expected a readable occurrence archive and a matching pin for an absolute path"}
    end
  end

  # Use only the bytes read above for the producer basis and extraction.
  defp verify(bytes, digest, pinned) do
    with {:ok, outer} <- members(bytes, []),
         true <- Enum.sort(Enum.map(outer, &elem(&1, 0))) == @outer,
         %{
           ~c"CHECKSUM" => sum,
           ~c"VERSION" => "3",
           ~c"metadata.config" => metadata,
           ~c"contents.tar.gz" => payload
         } <- Map.new(outer),
         true <- Base.encode16(:crypto.hash(:sha256, ["3", metadata, payload])) == sum,
         {:ok, files} <- members(payload, [:compressed]),
         true <- List.keymember?(files, ~c"mix.exs", 0) do
      {:ok, %{sha256: digest, files: files, pinned: pinned}}
    else
      _ -> {:error, "invalid occurrence archive, checksum or member list"}
    end
  end

  defp members(bytes, options) do
    source = {:binary, bytes}

    with {:ok, entries} <- :erl_tar.table(source, [:verbose | options]),
         true <- Enum.all?(entries, &(elem(&1, 1) == :regular)),
         {:ok, files} <- :erl_tar.extract(source, [:memory | options]),
         true <- length(entries) == length(files),
         true <- length(Enum.uniq_by(files, &elem(&1, 0))) == length(files),
         true <- Enum.all?(files, &regular_name?/1) do
      {:ok, files}
    else
      _ -> :error
    end
  end

  defp regular_name?({name, _bytes}) do
    path = List.to_string(name)

    Path.type(path) == :relative and not String.contains?(path, "\\") and
      Enum.all?(String.split(path, "/"), &(&1 not in ["", ".", ".."]))
  end
end
