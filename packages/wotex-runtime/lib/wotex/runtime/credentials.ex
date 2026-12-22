defmodule Wotex.Runtime.Credentials do
  @moduledoc """
  Supplies the password, token or key for a request.

  The Runtime calls your module just before each request, with the security names of the Thing
  Description, the Form and the context of the caller. Return what this one request needs.

  Do not put secrets in errors, metadata, process names or the options of your module: the
  Runtime keeps the module and its options, but not the credential itself.

  Storing, renewing and logging the use of credentials is up to you.
  """

  alias Wotex.Form
  alias Wotex.Runtime.Context

  @typedoc "Consumer-owned credential-provider configuration."
  @type config :: term()

  @doc "Resolves credential material for one selected Form and interaction."
  @callback resolve(map(), Form.t(), Context.t(), config()) ::
              {:ok, term()} | {:error, term()}
end
