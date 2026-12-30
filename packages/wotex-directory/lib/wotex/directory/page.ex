defmodule Wotex.Directory.Page do
  @moduledoc """
  A part of the list of Things.

  It has the entries in order, the version of the collection and `next_cursor`, which is `nil` on the last
  page. Use `next_query/2` to ask for the next one with the same settings.

  Your repository creates a page with `new/1` and says with `more?: true` that there are more entries. The
  directory checks it: the order, the number of entries, and whether none has expired.
  """

  alias Wotex.Directory.{Cursor, Entry, Error, OrderedEntries, Query, Timestamps}

  @enforce_keys [:entries, :collection_revision]
  defstruct [:entries, :next_cursor, :collection_revision]

  @type t :: %__MODULE__{
          entries: [Entry.t()],
          next_cursor: String.t() | nil,
          collection_revision: String.t()
        }

  @doc """
  Builds a page value and validates its structural fields.

  Options are `:entries`, `:collection_revision`, and `:more?`. A page that
  reports more entries must not be empty.
  """
  @spec new(keyword()) :: {:ok, t()} | {:error, Error.t()}
  def new(options) when is_list(options) do
    if valid_options?(options) do
      build(
        Keyword.get(options, :entries),
        Keyword.get(options, :collection_revision),
        Keyword.get(options, :more?, false)
      )
    else
      invalid()
    end
  end

  def new(_), do: invalid()

  @doc "Builds a page value or raises the returned typed error."
  @spec new!(keyword()) :: t()
  def new!(options) do
    case new(options) do
      {:ok, page} -> page
      {:error, error} -> raise error
    end
  end

  @doc "Validates a repository page against its query and activity time."
  @spec validate(t(), Query.t(), DateTime.t()) :: :ok | {:error, Error.t()}
  def validate(
        %__MODULE__{entries: entries, collection_revision: revision, next_cursor: _} = page,
        %Query{limit: limit, profile: :listing, format: format, cursor: _} = query,
        %DateTime{} = active_at
      )
      when format in [:array, :collection] do
    if valid_revision?(revision) and Timestamps.valid?(active_at) and
         OrderedEntries.valid?(entries, limit, &Entry.active?(&1, active_at)) do
      with :ok <- validate_continuation(page, query),
           :ok <- validate_next_cursor(page) do
        check_retrieval_times(entries, active_at)
      end
    else
      invalid()
    end
  end

  def validate(_, _, _), do: invalid()

  @doc "Builds the cursor-bound next query, or returns nil for a terminal page."
  @spec next_query(t(), Query.t()) :: Query.t() | nil
  def next_query(%__MODULE__{next_cursor: nil}, %Query{}), do: nil

  def next_query(%__MODULE__{} = page, %Query{} = query) do
    %Query{query | cursor: page.next_cursor}
  end

  @doc "Assigns one shared response-only retrieval time to every page entry."
  @spec mark_retrieved(t(), DateTime.t()) :: t()
  def mark_retrieved(%__MODULE__{} = page, %DateTime{} = now) do
    %{page | entries: Enum.map(page.entries, &Entry.mark_retrieved(&1, now))}
  end

  defp build(entries, collection_revision, more?) do
    page = %__MODULE__{entries: entries, collection_revision: collection_revision}

    with true <- is_boolean(more?) and valid_revision?(collection_revision),
         true <- is_list(entries) and not List.improper?(entries),
         true <- Enum.all?(entries, &Entry.valid?/1),
         {:ok, next_cursor} <- next_cursor(page, more?) do
      {:ok, %{page | next_cursor: next_cursor}}
    else
      _ -> invalid()
    end
  end

  defp next_cursor(_, false), do: {:ok, nil}
  defp next_cursor(%__MODULE__{entries: []}, true), do: :error

  defp next_cursor(%__MODULE__{} = page, true) do
    last = List.last(page.entries)

    case Cursor.encode(page.collection_revision, last.identifier) do
      {:ok, cursor} -> {:ok, cursor}
      {:error, _} -> :error
    end
  end

  defp valid_revision?(value), do: is_binary(value) and value != "" and String.valid?(value)

  defp valid_options?(options) do
    allowed = [:entries, :collection_revision, :more?]
    Keyword.keyword?(options) and Enum.all?(Keyword.keys(options), &(&1 in allowed))
  end

  defp check_retrieval_times([], _), do: :ok

  defp check_retrieval_times([entry | rest], now) do
    with :ok <- Timestamps.check_order(entry.registration.modified, now, :list) do
      check_retrieval_times(rest, now)
    end
  end

  defp validate_continuation(%__MODULE__{}, %Query{cursor: nil}), do: :ok

  defp validate_continuation(page, %Query{cursor: cursor}) do
    case Cursor.decode(cursor) do
      {:ok, %Cursor{collection_revision: revision}}
      when revision != page.collection_revision ->
        {:error, Error.new(:collection_changed, :listing, :list)}

      {:ok, %Cursor{last_identifier: last}} ->
        case page.entries do
          [first | _] when first.identifier <= last -> invalid()
          _ -> :ok
        end

      {:error, _} ->
        invalid()
    end
  end

  defp validate_next_cursor(%__MODULE__{next_cursor: nil}), do: :ok
  defp validate_next_cursor(%__MODULE__{entries: []}), do: invalid()

  defp validate_next_cursor(%__MODULE__{} = page) do
    last = List.last(page.entries)

    if Cursor.encode(page.collection_revision, last.identifier) == {:ok, page.next_cursor} do
      :ok
    else
      invalid()
    end
  end

  defp invalid, do: {:error, Error.new(:invalid_page, :listing, :list)}
end
