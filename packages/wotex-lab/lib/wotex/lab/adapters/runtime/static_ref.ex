# Compiled only when the optional package behind this seam is present;
# the base package stays usable without it.
if Code.ensure_loaded?(Wotex.Runtime.Transport) do
  defmodule Wotex.Lab.Adapters.Runtime.StaticRef do
    @moduledoc """
    Looks up passwords at the moment that they are needed.

    | Setting | Meaning |
    | --- | --- |
    | `references` | A map from the name of a security scheme to a reference, such as the name of an environment variable |
    | `lookup` | Your function that turns a reference into the password |

    Put only references in the settings, not passwords. The result is used for one call. If a reference is missing or your
    function fails, nothing is sent. Errors contain neither the reference nor the password.
    """

    @behaviour Wotex.Runtime.Credentials

    alias Wotex.Lab.Error

    @impl Wotex.Runtime.Credentials
    def resolve(%{names: names, definitions: definitions}, _, _, config)
        when is_list(names) and is_map(definitions) do
      with {:ok, references, lookup} <- configuration(config) do
        names
        |> Enum.reject(&nosec?(Map.get(definitions, &1)))
        |> Enum.reduce_while({:ok, %{}}, &resolve_name(&1, &2, references, lookup))
        |> finish()
      end
    end

    def resolve(_, _, _, _) do
      {:error,
       Error.new(:invalid_security_selection, :credentials, "security selection is invalid")}
    end

    defp resolve_name(name, {:ok, acc}, references, lookup) do
      with {:ok, reference} <- Map.fetch(references, name),
           {:ok, secret} <- lookup.(reference) do
        {:cont, {:ok, Map.put(acc, name, secret)}}
      else
        _ -> {:halt, {:error, unresolved(name)}}
      end
    end

    defp unresolved(name) do
      Error.new(:unresolved_reference, :credentials, "no secret reference for a selected scheme",
        details: %{security: name}
      )
    end

    defp configuration(%{references: references, lookup: lookup})
         when is_map(references) and is_function(lookup, 1),
         do: {:ok, references, lookup}

    defp configuration(_) do
      {:error,
       Error.new(:invalid_credential_config, :credentials, "references and lookup are required")}
    end

    defp finish({:ok, resolved}) when map_size(resolved) == 0, do: {:ok, nil}
    defp finish(result), do: result

    defp nosec?(%{"scheme" => "nosec"}), do: true
    defp nosec?(_), do: false
  end
end
