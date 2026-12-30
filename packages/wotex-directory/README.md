# Wotex Directory

Keep a searchable list of Things in your own database, following the W3C Discovery rules.

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_directory.svg)](https://hex.pm/packages/wotex_directory)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_directory)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_directory.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-directory/LICENSE)

A Thing Description Directory is the place where Things are registered, so that other
programs can find them. This package checks each description, asks your application
whether the caller may do this, handles expiry and versions, and returns pages of results.

You provide the storage and the access rules. The package has no database, web server or
background job.

## Installation

Wotex Directory 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex_directory, "~> 0.1"}
  ]
end
```

## Connect your application

A directory calls four modules:

| Module | Question it answers |
| --- | --- |
| `Wotex.Directory.Repository` | Where are the entries stored? |
| `Wotex.Directory.Authorization` | May this caller do this? |
| `Wotex.Directory.Identifier` | Which ID does a Thing without one get? |
| `Wotex.Directory.Clock` | What time is it? `Wotex.Directory.Clock.System` is included |

### Storage

This repository keeps entries in memory, separately for each tenant. Use it to try the
package, and as an example for your database:

```elixir
defmodule MyApp.MemoryRepository do
  @behaviour Wotex.Directory.Repository

  alias Wotex.Directory.{Entry, Page, Registration}

  def start_link(_options), do: Agent.start_link(fn -> %{} end)

  @impl true
  def fetch(agent, id, tenant) do
    with :error <- Map.fetch(Agent.get(agent, &tenant(&1, tenant)).entries, id), do: :not_found
  end

  @impl true
  def insert(agent, entry, tenant) do
    change(agent, tenant, fn entries ->
      if Map.has_key?(entries, entry.identifier),
        do: {:error, :already_exists},
        else: {{:ok, entry}, Map.put(entries, entry.identifier, entry)}
    end)
  end

  @impl true
  def replace(agent, entry, version, tenant) do
    change(agent, tenant, fn entries ->
      with :ok <- check_version(entries, entry.identifier, version),
           do: {{:ok, entry}, Map.put(entries, entry.identifier, entry)}
    end)
  end

  @impl true
  def delete(agent, id, version, tenant) do
    change(agent, tenant, fn entries ->
      with :ok <- check_version(entries, id, version), do: {:ok, Map.delete(entries, id)}
    end)
  end

  @impl true
  def list(agent, query, cursor, now, tenant) do
    %{entries: entries, revision: revision} = Agent.get(agent, &tenant(&1, tenant))
    revision = Integer.to_string(revision)

    if cursor && cursor.collection_revision != revision do
      {:error, :collection_changed}
    else
      found =
        entries
        |> Map.values()
        |> Enum.filter(&(Entry.active?(&1, now) and after?(&1, cursor)))
        |> Enum.sort_by(& &1.identifier)

      Page.new(
        entries: Enum.take(found, query.limit),
        collection_revision: revision,
        more?: length(found) > query.limit
      )
    end
  end

  @impl true
  def expire_due(agent, cutoff, limit, strategy, tenant) do
    change(agent, tenant, fn entries ->
      due =
        entries
        |> Map.values()
        |> Enum.filter(&due?(&1, cutoff, strategy))
        |> Enum.sort_by(& &1.identifier)
        |> Enum.take(limit)

      expire(entries, due, strategy)
    end)
  end

  defp expire(_entries, [], _strategy), do: {:error, :nothing_due}

  defp expire(entries, due, :purge),
    do: {{:ok, due}, Map.drop(entries, Enum.map(due, & &1.identifier))}

  defp expire(entries, due, :retain) do
    expired = Enum.map(due, &%{&1 | state: :expired, version: &1.version + 1})
    {{:ok, expired}, Map.merge(entries, Map.new(expired, &{&1.identifier, &1}))}
  end

  defp due?(%{state: :expired}, _cutoff, :retain), do: false
  defp due?(entry, cutoff, _strategy), do: Registration.expired?(entry.registration, cutoff)

  defp after?(_entry, nil), do: true
  defp after?(entry, cursor), do: entry.identifier > cursor.last_identifier

  defp check_version(entries, id, version) do
    case entries do
      %{^id => %{version: ^version}} -> :ok
      %{^id => _} -> {:error, :conflict}
      _ -> {:error, :not_found}
    end
  end

  # One change is one step for all callers, and moves the revision once.
  defp change(agent, tenant, fun) do
    Agent.get_and_update(agent, fn tenants ->
      %{entries: entries, revision: revision} = tenant(tenants, tenant)

      case fun.(entries) do
        {:error, :nothing_due} ->
          {{:ok, []}, tenants}

        {:error, _} = error ->
          {error, tenants}

        {result, changed} ->
          {result, Map.put(tenants, tenant, %{entries: changed, revision: revision + 1})}
      end
    end)
  end

  defp tenant(tenants, tenant), do: Map.get(tenants, tenant, %{entries: %{}, revision: 0})
end
```

In a database, `insert/3`, `replace/4`, `delete/4` and `expire_due/5` must each be one
transaction. Compare the version in the same statement that changes the row. The
documentation of `Wotex.Directory.Repository` has the complete rules.

### Access and IDs

```elixir
defmodule MyApp.Access do
  @behaviour Wotex.Directory.Authorization

  @impl true
  def authorize(_state, %{role: :admin}, _operation, _target, _context), do: :ok

  def authorize(_state, _user, operation, _target, _context) when operation in [:get, :list],
    do: :ok

  def authorize(_state, _user, _operation, _target, _context), do: :deny
end

defmodule MyApp.Identifier do
  @behaviour Wotex.Directory.Identifier

  @impl true
  def generate(_state),
    do: {:ok, "urn:example:" <> Base.encode16(:crypto.strong_rand_bytes(16), case: :lower)}
end
```

Access is checked before anything is read, so a refused caller cannot find out whether an
entry exists.

## Register and find Things

```elixir
alias Wotex.Directory
alias Wotex.Directory.{Context, Service}

describe = fn title ->
  {:ok, thing} =
    Wotex.ThingDescription.from_map(%{
      "@context" => Wotex.td_context_1_1(),
      "id" => "urn:example:" <> title,
      "title" => title,
      "securityDefinitions" => %{"none" => %{"scheme" => "nosec"}},
      "security" => ["none"]
    })

  thing
end

{:ok, repository} = MyApp.MemoryRepository.start_link([])

{:ok, directory} =
  Service.new(
    repository: {MyApp.MemoryRepository, repository},
    authorization: {MyApp.Access, nil},
    clock: {Directory.Clock.System, nil},
    identifier: {MyApp.Identifier, nil},
    introduction: describe.("directory")
  )

admin = Context.new!(%{role: :admin}, repository: "tenant-1")
guest = Context.new!(%{role: :guest}, repository: "tenant-1")

{:ok, _} = Directory.register(directory, describe.("lamp"), admin)
{:ok, _} = Directory.register(directory, describe.("pump"), admin)

{:ok, lamp} = Directory.get(directory, "urn:example:lamp", guest)
{:ok, first} = Directory.list(directory, guest, limit: 1)
{:ok, second} = Directory.list(directory, guest, limit: 1, cursor: first.next_cursor)
{:error, %{code: :forbidden}} = Directory.delete(directory, "urn:example:lamp", guest)
```

`directory` is only configuration. There is no process to supervise except your own
repository.

If an entry is added, changed or removed while someone is paging, the next page returns
`:collection_changed`. Start again from the first page.

## Change and remove

```elixir
{:ok, changed} =
  Directory.patch(directory, "urn:example:lamp", %{"title" => "Desk lamp"}, admin,
    if_version: lamp.version
  )

{:error, %{code: :conflict}} =
  Directory.delete(directory, "urn:example:lamp", admin, if_version: lamp.version)

{:ok, _} =
  Directory.delete(directory, "urn:example:lamp", admin, if_version: changed.entry.version)
```

`if_version` makes sure that you do not overwrite someone else's change.

A patch follows JSON Merge Patch: `null` removes a member, and a list replaces the
complete old list. The result must still be a valid Thing Description. A patch cannot set
`created`, `modified` or `retrieved`.

`Wotex.Directory.Event.from_mutation/2` turns a successful change into the data of a
`thing_created`, `thing_updated` or `thing_deleted` event. Sending it is up to you.

## Remove expired entries

The Directory stops returning an entry at its exact deadline. A `ttl` of one second
from `12:00:00.900123Z` expires at `12:00:01.900123Z`. Keep the fractional
seconds in storage. If you have older records with deadlines rounded down to
whole seconds, check them against `modified` and `ttl` before upgrading.
Reading an entry leaves stored timestamps unchanged.

Call `expire/3` regularly from your own job to remove expired entries from storage.

```elixir
{:ok, %{entries: []}} = Directory.expire(directory, admin, limit: 100)
```

## Errors

Every failure is a `Wotex.Directory.Error`. Use `code` in your code; `phase` and `path`
say where it went wrong. Errors never contain a description, a user or your database's own
error. If your modules raise, the package does not catch it.

## Not supported

- Search with JSONPath, XPath or SPARQL.
- HTTP routes and event streams. Your web application provides these.

The package follows W3C WoT Discovery of 2023-12-05 and Thing Description 1.1. It is not
certified by the W3C.

## Development

Run commands from the repository root:

```console
mix pkg wotex-directory test test/wotex/directory/directory_test.exs
mix check.fast --package wotex-directory
mix pkg wotex-directory check --no-retry
```

| Read | For |
| --- | --- |
| [Specification](../../docs/packages/wotex-directory/specs/WTD.01-directory-contract.md) | Every rule |
| [Testing a repository](../../docs/packages/wotex-directory/plans/repository-port-evidence.md) | The test suite that storage must pass |
| [Tested claims](../../docs/packages/wotex-directory/plans/claim-compatibility-matrix.md) | What is tested, and against which versions |
| [Checking the package](../../docs/packages/wotex-directory/test-lanes.md) | The complete check, archives and release evidence |

## License

[Apache-2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex-directory/LICENSE)
