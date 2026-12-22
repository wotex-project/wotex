defmodule Wotex.Directory.Identifier do
  @moduledoc """
  Creates an ID for a Thing Description that has none.

  You implement this, for example with `"urn:uuid:"` and a random UUID. The result must be an absolute IRI:
  a scheme, a colon and more, without spaces.

  `valid?/1` checks only this form. If the ID already exists, the directory returns an error.
  """

  @callback generate(state :: term()) :: {:ok, String.t()} | {:error, term()}

  @spec valid?(term()) :: boolean()
  @doc "Reports whether a term is a non-empty absolute IRI string."
  def valid?(identifier) when is_binary(identifier) do
    String.valid?(identifier) and identifier != "" and no_space_or_control?(identifier) and
      absolute?(identifier)
  end

  def valid?(_), do: false

  defp no_space_or_control?(identifier) do
    not Regex.match?(~r/[\x00-\x20]/u, identifier)
  end

  defp absolute?(identifier) do
    case URI.parse(identifier) do
      %URI{scheme: scheme} when is_binary(scheme) ->
        Regex.match?(~r/\A[A-Za-z][A-Za-z0-9+.-]*\z/, scheme)

      _ ->
        false
    end
  end
end
