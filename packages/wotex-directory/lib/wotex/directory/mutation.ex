defmodule Wotex.Directory.Mutation do
  @moduledoc """
  The result of a successful change.

  It has the operation, what happened (created, replaced, patched or deleted) and the entry with its new
  version. Your web server turns this into an answer, for example 201 for created.
  """

  alias Wotex.Directory.Entry

  @enforce_keys [:operation, :status, :entry]
  defstruct [:operation, :status, :entry]

  @type operation :: :register | :replace | :patch | :delete
  @type status :: :created | :replaced | :patched | :deleted
  @type t :: %__MODULE__{operation: operation(), status: status(), entry: Entry.t()}
end
