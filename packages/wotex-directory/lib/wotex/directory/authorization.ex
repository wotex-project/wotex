defmodule Wotex.Directory.Authorization do
  @moduledoc """
  Decides who may do what in the directory.

  You implement this. It is called before every read and write, also when a Thing without an ID is added
  and when expired entries are removed. You get your own state, the person or service that asks, the
  operation, the entry or collection, and your context.

  | Return | Meaning |
  | --- | --- |
  | `:ok` | Allowed |
  | `:deny` | Not allowed |
  | `{:error, reason}` | You could not decide, for example because a service is down |

  In the last two cases the storage is not used. The caller does not learn whether an entry exists.
  """

  @type operation :: :register | :get | :replace | :patch | :delete | :list | :expire
  @type target :: :collection | {:entry, String.t()}

  @doc "Authorizes one directory operation before any repository access occurs."
  @callback authorize(
              state :: term(),
              principal :: term(),
              operation(),
              target(),
              context :: term()
            ) :: :ok | :deny | {:error, term()}
end
