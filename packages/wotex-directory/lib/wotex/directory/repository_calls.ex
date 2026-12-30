defmodule Wotex.Directory.RepositoryCalls do
  @moduledoc false

  alias Wotex.Directory.{Context, Cursor, Entry, Error, OrderedEntries, Page}
  alias Wotex.Directory.{Query, Registration, Repository, Service}

  @typep result(value) :: {:ok, value} | {:error, Error.t()}

  @doc "Reads one authorized entry and reports absence to the caller."
  @spec fetch(Service.t(), String.t(), Context.t(), atom()) :: result(Entry.t())
  def fetch(service, id, context, operation) do
    case fetch_optional(service, id, context, operation) do
      :not_found -> error(:not_found, operation, id)
      result -> result
    end
  end

  @doc "Reads one entry, keeping absence distinct for named registration."
  @spec fetch_optional(Service.t(), String.t(), Context.t(), atom()) ::
          result(Entry.t()) | :not_found
  def fetch_optional(service, id, context, operation) do
    {module, state} = service.repository

    case module.fetch(state, id, context.repository) do
      {:ok, %Entry{identifier: ^id} = entry} ->
        if Entry.valid?(entry), do: {:ok, entry}, else: failure(operation, id)

      :not_found ->
        :not_found

      {:error, :not_found} ->
        :not_found

      _ ->
        failure(operation, id)
    end
  end

  @doc "Inserts once and requires the repository to return the exact submitted entry."
  @spec insert(Service.t(), Entry.t(), Context.t()) :: result(Entry.t())
  def insert(service, entry, context) do
    {module, state} = service.repository
    stored = Entry.for_storage(entry)

    case module.insert(state, stored, context.repository) do
      {:ok, ^stored} ->
        {:ok, stored}

      {:error, reason} when reason in [:already_exists, :conflict] ->
        error(:conflict, :register, entry.identifier)

      _ ->
        failure(:register, entry.identifier)
    end
  end

  @doc "Replaces the expected version once and checks the exact stored value."
  @spec replace(Service.t(), Entry.t(), pos_integer(), Context.t(), atom()) :: result(Entry.t())
  def replace(service, entry, expected_version, context, operation) do
    {module, state} = service.repository
    stored = Entry.for_storage(entry)

    case module.replace(state, stored, expected_version, context.repository) do
      {:ok, ^stored} ->
        {:ok, stored}

      {:error, reason} when reason in [:conflict, :not_found] ->
        error(reason, operation, entry.identifier)

      _ ->
        failure(operation, entry.identifier)
    end
  end

  @doc "Deletes the expected version without retrying a failed precondition."
  @spec delete(Service.t(), String.t(), pos_integer(), Context.t()) :: :ok | {:error, Error.t()}
  def delete(service, id, expected_version, context) do
    {module, state} = service.repository

    case module.delete(state, id, expected_version, context.repository) do
      :ok -> :ok
      {:error, reason} when reason in [:conflict, :not_found] -> error(reason, :delete, id)
      _ -> failure(:delete, id)
    end
  end

  @doc "Obtains one snapshot and validates the entries, cursor and revision."
  @spec list(Service.t(), Query.t(), Cursor.t() | nil, DateTime.t(), Context.t()) ::
          result(Page.t())
  def list(service, query, cursor, active_at, context) do
    {module, state} = service.repository

    case module.list(state, query, cursor, active_at, context.repository) do
      {:ok, %Page{} = page} ->
        with :ok <- Page.validate(page, query, active_at), do: {:ok, page}

      {:error, :collection_changed} ->
        {:error, Error.new(:collection_changed, :listing, :list)}

      _ ->
        failure(:list, nil)
    end
  end

  @doc "Checks the result of one authorized expiry batch against its cutoff and strategy."
  @spec expire(Service.t(), DateTime.t(), pos_integer(), Repository.strategy(), Context.t()) ::
          result([Entry.t()])
  def expire(service, cutoff, limit, strategy, context) do
    {module, state} = service.repository

    with {:ok, entries} <- module.expire_due(state, cutoff, limit, strategy, context.repository),
         true <- OrderedEntries.valid?(entries, limit, &due?(&1, cutoff, strategy)) do
      {:ok, entries}
    else
      _ -> failure(:expire, nil)
    end
  end

  defp due?(entry, cutoff, strategy) do
    Registration.expired?(entry.registration, cutoff) and
      (strategy == :purge or entry.state == :expired)
  end

  defp failure(operation, id), do: error(:repository_failure, operation, id)

  defp error(reason, operation, id) do
    {:error, Error.new(reason, :repository, operation, identifier: id)}
  end
end
