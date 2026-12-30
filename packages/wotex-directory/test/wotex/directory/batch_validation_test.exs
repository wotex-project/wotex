defmodule Wotex.Directory.BatchValidationTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Directory
  alias Wotex.Directory.{Entry, Error, Fixtures, Page, Query, Registration}
  alias Wotex.Directory.{StubRepository, TestClock, TestService}

  @now ~U[2026-09-02 10:00:00.900123Z]
  @id "urn:example:sensor"

  test "retrieval and expiry meet at the exact deadline" do
    %{context: context, service: service} = TestService.build(now: @now)

    assert {:ok, _} =
             Directory.register(service, Fixtures.thing_description(@id), context,
               registration: %{"ttl" => 1}
             )

    deadline = DateTime.add(@now, 1)
    before = DateTime.add(deadline, -1, :microsecond)
    earlier = %{service | clock: {TestClock, before}}
    due = %{service | clock: {TestClock, deadline}}

    assert {:ok, entry} = Directory.get(earlier, @id, context)
    assert entry.registration.retrieved == before
    assert {:ok, %{entries: [^entry]}} = Directory.list(earlier, context)
    assert {:ok, %{entries: []}} = Directory.expire(earlier, context)
    assert {:error, %Error{code: :expired}} = Directory.get(due, @id, context)
    assert {:ok, %{entries: []}} = Directory.list(due, context)

    assert {:ok, %{entries: [%{state: :expired}]}} =
             Directory.expire(due, context, strategy: :retain)

    assert {:ok, %{entries: []}} = Directory.expire(due, context, strategy: :retain)
  end

  test "reads reject regressed clocks without manufacturing invalid entries" do
    stored = entry(@id)

    %{service: service, context: context} =
      TestService.build(entries: [stored], now: DateTime.add(@now, -1, :microsecond))

    assert {:error, %Error{code: :clock_regression, phase: :clock}} =
             Directory.get(service, @id, context)

    assert {:error, %Error{code: :clock_regression, phase: :clock}} =
             Directory.list(service, context)

    assert {:ok, result} = Directory.get(%{service | clock: {TestClock, @now}}, @id, context)
    assert Registration.valid?(result.registration)
    assert Entry.valid?(Entry.for_storage(result))
  end

  test "invalid batches reject excess, out-of-order, duplicate and improper results" do
    %{service: service, context: context} = TestService.build(now: @now)
    [a, b, c] = Enum.map(~w(a é 雪), &entry("urn:example:" <> &1))

    for entries <- [
          [a, b, c],
          [a, a],
          [c, b],
          [a | :improper],
          [:invalid],
          [Map.delete(a, :registration)]
        ] do
      listing = %Page{entries: entries, collection_revision: "r1"}
      source = reply(service, %{list: {:ok, listing}, expire_due: {:ok, entries}})
      assert {:error, %Error{code: :invalid_page}} = Directory.list(source, context, limit: 2)

      assert {:error, %Error{code: :repository_failure}} =
               Directory.expire(source, context, limit: 2)
    end

    assert {:error, %Error{code: :invalid_page}} =
             Page.new(entries: [a | :improper], collection_revision: "r1")

    assert {:ok, page} = Page.new(entries: [a, b, c], collection_revision: "r1", more?: true)
    assert {:ok, query} = Query.new(limit: 3)
    assert :ok = Page.validate(page, query, @now)

    assert {:error, %Error{code: :invalid_page}} =
             Page.validate(Map.delete(page, :next_cursor), query, @now)
  end

  test "a stored entry has no response timestamp and retains all required fields" do
    %{service: service, context: context} = TestService.build(now: @now)
    valid = entry(@id)
    registration = valid.registration

    for bad <- [
          Entry.mark_retrieved(valid, @now),
          Map.delete(valid, :version),
          %{valid | registration: Map.delete(registration, :retrieved)},
          %{valid | registration: %{registration | created: Map.delete(@now, :day)}},
          %{valid | thing_description: Map.delete(valid.thing_description, :document)},
          %{valid | thing_description: %{valid.thing_description | document: %{"id" => @id}}}
        ] do
      page = %Page{entries: [bad], collection_revision: "r1"}
      source = reply(service, %{fetch: {:ok, bad}, list: {:ok, page}})
      assert {:error, %Error{code: :repository_failure}} = Directory.get(source, @id, context)
      assert {:error, %Error{code: :invalid_page}} = Directory.list(source, context)
    end
  end

  test "write acknowledgements preserve exact values and scalar representations" do
    %{service: service, context: context} = TestService.build(now: @now)
    td = Fixtures.thing_description(@id)
    extension = %{"urn:example:scale" => 1}
    request = [registration: extension]
    {:ok, registration} = Registration.create(@now, {:present, extension}, :register)
    {:ok, expected} = Entry.new(@id, td, registration)
    changed = put_in(expected.registration.extensions["urn:example:scale"], 1.0)

    assert expected == changed
    refute expected === changed

    for returned <- [expected, changed] do
      replacement = %{returned | version: 2}
      create = reply(service, %{fetch: :not_found, insert: {:ok, returned}})
      update = reply(service, %{fetch: {:ok, expected}, replace: {:ok, replacement}})
      inserted = Directory.register(create, td, context, request)
      replaced = Directory.replace(update, @id, td, context, request)

      if returned === expected do
        assert {:ok, %{entry: ^expected}} = inserted
        assert {:ok, %{entry: ^replacement}} = replaced
      else
        assert {:error, %Error{code: :repository_failure}} = inserted
        assert {:error, %Error{code: :repository_failure}} = replaced
      end
    end
  end

  test "an incomplete query cannot reach authorization or storage" do
    %{service: service, context: context} = TestService.build(now: @now)
    assert {:ok, query} = Query.new(limit: 1)

    for key <- [:limit, :cursor, :profile, :format] do
      assert {:error, %Error{code: :invalid_request}} =
               Directory.query(service, Map.delete(query, key), context)
    end

    refute_received {:authorize, _, _, _, _}
  end

  test "an invalid clock never reaches the listing or expiry callback" do
    %{service: service, context: context} = TestService.build(now: Map.delete(@now, :hour))
    source = reply(service, %{})
    assert {:error, %Error{code: :clock_failure}} = Directory.list(source, context)
    assert {:error, %Error{code: :clock_failure}} = Directory.expire(source, context)
  end

  defp entry(id) do
    {:ok, registration} = Registration.create(@now, :absent, :register)
    {:ok, entry} = Entry.new(id, Fixtures.thing_description(id), registration)
    entry
  end

  defp reply(service, results), do: %{service | repository: {StubRepository, results}}
end
