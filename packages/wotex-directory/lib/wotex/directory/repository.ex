defmodule Wotex.Directory.Repository do
  @moduledoc """
  Stores the entries, for example in PostgreSQL.

  You implement this. The directory calls each function once: it does not try again, and does not combine
  two calls in one transaction.

  ## What each function must guarantee

  | Function | Rule |
  | --- | --- |
  | `fetch/3` | Read one entry that was completely saved |
  | `insert/3` | Return `{:error, :already_exists}` if the ID exists. If two callers add the same ID at the same time, only one may succeed |
  | `replace/4`, `delete/4` | Compare the version and make the change in *one* step. Return `{:error, :conflict}` for another version and `{:error, :not_found}` if there is no entry |
  | `list/5` | All entries of a page come from the same moment |
  | `expire_due/5` | Choose and change the entries in one transaction |

  In SQL, put the version in the `WHERE` of the update. If you read it first and then write, two changes can
  both succeed.

  The collection has a version too. Raise it by one for each successful change, also if that changed many
  entries. If no entry had expired, do not raise it.

  If you also want to save an event with each change, do that in the transaction of your own function. The
  package has a test suite that you can run against your repository; see the README.
  """

  alias Wotex.Directory.{Cursor, Entry, Page, Query}

  @type state :: term()
  @type context :: term()
  @type strategy :: :purge | :retain

  @doc """
  Fetches one entry by identifier from committed state.

  The callback interprets no consumer scope beyond the supplied context and
  reports absence as `:not_found` or `{:error, :not_found}`.
  """
  @callback fetch(state(), String.t(), context()) ::
              {:ok, Entry.t()} | :not_found | {:error, term()}

  @doc """
  Atomically creates a new entry.

  The callback must reject an existing identifier with
  `{:error, :already_exists}`. A named registration that loses this race is
  reported to the caller as `conflict`; the package never retries it.
  """
  @callback insert(state(), Entry.t(), context()) ::
              {:ok, Entry.t()} | {:error, :already_exists | term()}

  @doc """
  Atomically replaces an entry only when its expected version matches.

  The comparison and the write are one step; a mismatch is `{:error, :conflict}`
  and an absent entry is `{:error, :not_found}`.
  """
  @callback replace(state(), Entry.t(), pos_integer(), context()) ::
              {:ok, Entry.t()} | {:error, :conflict | :not_found | term()}

  @doc """
  Atomically deletes an entry only when its expected version matches.

  The comparison and the delete are one step; a mismatch is
  `{:error, :conflict}` and an absent entry is `{:error, :not_found}`.
  """
  @callback delete(state(), String.t(), pos_integer(), context()) ::
              :ok | {:error, :conflict | :not_found | term()}

  @doc """
  Lists one bounded keyset page of active entries.

  The callback excludes entries that are expired at `active_at`, orders by
  identifier in ascending Unicode code point order, and returns at most
  `query.limit` entries built with `Wotex.Directory.Page.new/1`.

  `cursor` is `nil` for the first page. Otherwise it is a decoded
  `Wotex.Directory.Cursor` and the callback selects only entries whose
  identifier is greater than `cursor.last_identifier`. When
  `cursor.collection_revision` is no longer the current collection revision the
  callback returns `{:error, :collection_changed}` and never silently pages
  into a different mutation generation. Membership that changed only because an
  entry reached absolute expiry does not change the collection revision.
  """
  @callback list(state(), Query.t(), Cursor.t() | nil, DateTime.t(), context()) ::
              {:ok, Page.t()} | {:error, :collection_changed | term()}

  @doc """
  Expires at most `limit` due entries in one bounded transaction.

  `retain` selects only due active entries, changes each to `expired`, and
  advances each selected version once. `purge` removes due active entries and
  due entries previously retained as expired. Returned entries are ordered by
  identifier in ascending Unicode code point order.
  """
  @callback expire_due(state(), DateTime.t(), pos_integer(), strategy(), context()) ::
              {:ok, [Entry.t()]} | {:error, term()}
end
