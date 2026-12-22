# Compiled only when the optional package behind this seam is present;
# the base package stays usable without it.
if Code.ensure_loaded?(Wotex.Directory.Repository) do
  defmodule Wotex.Lab.Adapters.Directory.Authorization do
    @moduledoc """
    Decides who may use a Directory in an experiment.

    | State | Meaning |
    | --- | --- |
    | `:allow_all` | Everyone may do everything. Only for experiments that you throw away |
    | `%{principal => [operation]}` | Only the listed operations |

    To check a tenant too, use `{:tenant, name, operations}` in the map and put the name in the `authorization` value of the
    request context. Who the caller is, must be checked before.
    """

    @behaviour Wotex.Directory.Authorization

    @impl Wotex.Directory.Authorization
    def authorize(:allow_all, _, _, _, _), do: :ok

    def authorize(policy, principal, operation, _, context) when is_map(policy) do
      case Map.get(policy, principal) do
        nil -> :deny
        allowed -> decide(allowed, operation, context)
      end
    end

    def authorize(_, _, _, _, _),
      do: {:error, :invalid_policy}

    defp decide({:tenant, tenant, operations}, operation, {:tenant, tenant}),
      do: decide(operations, operation, nil)

    defp decide({:tenant, _, _}, _, _), do: :deny

    defp decide(operations, operation, _) when is_list(operations) do
      if operation in operations, do: :ok, else: :deny
    end
  end
end
