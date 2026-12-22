# Compiled only when the optional package behind this seam is present;
# the base package stays usable without it.
if Code.ensure_loaded?(Wotex.Runtime.Transport) do
  defmodule Wotex.Lab.Adapters.Runtime.NoSec do
    @moduledoc """
    Lets you use Things that need no password.

    It works only if the security of the Form is `nosec`. For any other, you get an error, so a protected Thing is never
    called without a password by accident.
    """

    @behaviour Wotex.Runtime.Credentials

    alias Wotex.Lab.Error

    @impl Wotex.Runtime.Credentials
    def resolve(%{definitions: definitions}, _, _, _) when is_map(definitions) do
      if Enum.all?(definitions, fn {_, definition} -> nosec?(definition) end) do
        {:ok, nil}
      else
        {:error,
         Error.new(:security_scheme_not_nosec, :credentials, "selected security is not nosec")}
      end
    end

    def resolve(_, _, _, _) do
      {:error,
       Error.new(:invalid_security_selection, :credentials, "security selection is invalid")}
    end

    defp nosec?(%{"scheme" => "nosec"}), do: true
    defp nosec?(_), do: false
  end
end
