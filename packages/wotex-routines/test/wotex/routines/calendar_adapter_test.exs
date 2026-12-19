defmodule Wotex.Routines.CalendarAdapterTest do
  @moduledoc false

  # Only adapter control flow is simulated here. Real producer semantics have
  # their separate extracted-archive lane. Synchronous execution and restoration
  # keep the selected published dependency's absence test intact.
  use ExUnit.Case, async: false

  alias Wotex.Routines.Calendar, as: Adapter
  alias Wotex.Routines.{CalendarRequest, Compiler, Error, Limits, Profile, Schedule}

  setup_all do
    Code.ensure_loaded!(ExBooking)
    {ExBooking, original, file} = :code.get_object_code(ExBooking)

    {_, diagnostics} =
      Code.with_diagnostics([log: false], fn ->
        Code.compile_string(
          """
          defmodule ExBooking do
            @moduledoc false

            def occurrences("work", _, _), do: {:error, {:limit, :occurrences, :work}}
            def occurrences("cursor", _, _), do: {:error, {:stale, :occurrences, :cursor_basis}}
            def occurrences("refuse", _, _), do: {:error, {:private, "PRIVATE_PRODUCER_CANARY"}}
            def occurrences("throw", _, _), do: throw("PRIVATE_PRODUCER_CANARY")
            def occurrences("exit", _, _), do: exit("PRIVATE_PRODUCER_CANARY")
            def occurrences("missing", _, _), do: {:ok, %{__struct__: ExBooking.OccurrencePage, other: [], next_cursor: nil}}
            def occurrences("wrong", _, _), do: :unexpected
            def occurrences("raise", _, _), do: raise("PRIVATE_PRODUCER_CANARY")
            def occurrences(rule, start, options) do
              key = {Wotex.Routines.CalendarAdapterTest, :calls}
              Process.put(key, Process.get(key, 0) + 1)
              offset = if options[:cursor], do: options[:cursor].next_offset_days, else: 0
              values = for index <- offset..2 do
                utc = DateTime.add(start, index * 86400, :second, Calendar.UTCOnlyTimeZoneDatabase)
                %{__struct__: ExBooking.Occurrence, nominal: DateTime.to_naive(utc),
                  starts_at: utc, ordinal: index + 1, resolution: :unique}
              end
              unfiltered = values
              values = Enum.filter(values, &(DateTime.compare(&1.starts_at, options[:from]) != :lt and DateTime.compare(&1.starts_at, options[:until]) == :lt))
              selected = Enum.take(values, options[:limit])
              next = if length(values) > length(selected),
                do: %{__struct__: ExBooking.OccurrenceCursor, basis: "fixture", next_offset_days: List.last(selected).ordinal, emitted_count: length(selected)},
                else: nil
              selected = case rule do
                "bad-list" -> nil
                "many" -> values
                "improper" -> [hd(selected) | :bad_tail]
                "hidden-digits" -> [Map.update!(hd(selected), :starts_at, &%{&1 | microsecond: {123000, 1}})]
                "shifted-fraction" -> [Map.update!(hd(selected), :nominal, &%{&1 | microsecond: {123000, 3}})]
                "milliseconds" -> [Map.merge(hd(selected), %{nominal: %{hd(selected).nominal | microsecond: {123000, 3}}, starts_at: %{hd(selected).starts_at | microsecond: {123000, 6}}})]
                "offset" -> [Map.update!(hd(selected), :starts_at, &%{&1 | utc_offset: 60})]
                "month" -> [Map.update!(hd(selected), :nominal, &%{&1 | month: 13})]
                "extra" -> [Map.update!(hd(selected), :nominal, &Map.put(&1, :extra, true))]
                "bad-order" -> Enum.reverse(selected)
                "unfiltered" -> unfiltered
                "repeated-instant" -> [hd(values), %{hd(values) | ordinal: 2}]
                "repeated-ordinal" -> [hd(values), %{List.last(values) | ordinal: 1}]
                "bad-shape" -> [%{}]
                "bad-coordinate" -> [Map.put(hd(selected), :starts_at, nil)]
                "precision" -> [Map.update!(hd(selected), :starts_at, &%{&1 | microsecond: {1, 6}})]
                "bad-resolution" -> [Map.put(hd(selected), :resolution, :shifted)]
                _ -> selected
              end
              next = if rule == "bad-cursor", do: %{}, else: next
              %{__struct__: ExBooking.OccurrencePage, occurrences: selected, next_cursor: next}
              |> then(&{:ok, &1})
            end
          end
          """,
          "synthetic-adapter-producer.ex"
        )
      end)

    assert [%{severity: :warning, message: message}] = diagnostics
    assert String.contains?(message, "redefining module ExBooking")

    on_exit(fn ->
      :code.purge(ExBooking)
      :code.delete(ExBooking)
      {:module, ExBooking} = :code.load_binary(ExBooking, file, original)
    end)

    corpus =
      :wotex_routines
      |> :code.priv_dir()
      |> List.to_string()
      |> Path.join("vectors/wro-01.json")
      |> File.read!()
      |> JSON.decode!()

    {:ok, limits} = Limits.new(corpus["limits"])

    {:ok, profile} =
      Profile.new(%{
        "source_bytes" => 65_536,
        "source_depth" => 32,
        "expanded_nodes" => 64,
        "predicate_nodes" => 64,
        "invocation_depth" => 4,
        "parallel_width" => 4,
        "effects" => 16,
        "waits" => 16,
        "active_definitions" => 64,
        "active_runs" => 64,
        "pending_work" => 64,
        "run_ms" => 86_400_000
      })

    %{
      limits: limits,
      profile: profile,
      time: %{
        "epoch" => "boot:1",
        "elapsed_ms" => 1,
        "clock_generation" => "clock:1",
        "utc_low_ms" => nil,
        "utc_high_ms" => nil
      }
    }
  end

  test "retained pages preserve integer coordinates in both time grammars", c do
    request = request(c, "good", 1)
    program = program(c, request)

    independent =
      Map.merge(c.time, %{
        "format" => "wotex.routines.time@2",
        "utc_generation" => "utc:1",
        "utc_low_ms" => 0,
        "utc_high_ms" => 0
      })

    for time <- [c.time, independent] do
      assert {:ok, page} = Adapter.page(request, time, c.limits)
      [one] = page.occurrences

      for point <- [
            %{one | "ordinal" => 1.0},
            put_in(one, ["event", "due_ms"], one["due_ms"] * 1.0)
          ] do
        altered = %{page | occurrences: [point]}
        assert {:error, %Error{code: :stale_calendar_page}} = Adapter.to_map(altered, c.limits)

        assert {:error, %Error{code: :stale_calendar_page}} =
                 Adapter.event(altered, one, program, time, c.profile, c.limits)
      end
    end
  end

  test "malformed retained shapes and limits fail before a producer call", c do
    request = request(c, "good", 1)
    program = program(c, request)
    assert {:ok, page} = Adapter.page(request, c.time, c.limits)
    calls = Process.get({__MODULE__, :calls})
    [one] = page.occurrences

    for bad <- [nil, %{}, %{c.limits | data: %{}}] do
      assert {:error, %Error{code: :invalid_limits}} = Adapter.to_map(page, bad)

      assert {:error, %Error{code: :invalid_limits}} =
               Adapter.event(page, one, program, c.time, c.profile, bad)
    end

    for field <- [:time, :request, :occurrences, :next_cursor] do
      assert {:error, %Error{code: :invalid_calendar_page}} =
               Adapter.to_map(replace_field(page, field), c.limits)
    end

    for field <- [:schedule, :query, :database, :cursor] do
      assert {:error, %Error{code: :invalid_calendar_request}} =
               Adapter.page(replace_field(request, field), c.time, c.limits)
    end

    for field <- [:basis_digest, :clock_generation, :producer_cursor] do
      bad = %{request | cursor: replace_field(page.next_cursor, field)}
      assert {:error, %Error{code: :invalid_calendar_cursor}} = Adapter.page(bad, c.time, c.limits)
    end

    assert Process.get({__MODULE__, :calls}) == calls
  end

  defp replace_field(value, field), do: Map.put(Map.delete(value, field), :other, nil)

  test "adapter preserves bounded members, cursor and event identity under regeneration", c do
    request = request(c, "good", 1)
    assert {:ok, first} = Adapter.page(request, c.time, c.limits)
    assert {:ok, wire} = Adapter.to_map(first, c.limits)
    assert wire["has_more"]
    assert {:ok, second} = Adapter.page(%{request | cursor: first.next_cursor}, c.time, c.limits)
    assert hd(second.occurrences)["ordinal"] == 2
    assert hd(first.occurrences)["due_ms"] == 1_791_874_800_000

    assert {:error, %Error{code: :stale_calendar_page}} =
             Adapter.to_map(%{first | occurrences: []}, c.limits)

    program = program(c, request)

    assert {:ok, event} =
             Adapter.event(first, hd(first.occurrences), program, c.time, c.profile, c.limits)

    assert event.data["original"] == hd(first.occurrences)["original"]

    assert {:error, %Error{code: :stale_temporal_projection}} =
             Adapter.event(
               first,
               hd(first.occurrences),
               program,
               %{c.time | "clock_generation" => "clock:2"},
               c.profile,
               c.limits
             )

    assert {:error, %Error{code: :stale_temporal_projection}} =
             Adapter.event(first, hd(second.occurrences), program, c.time, c.profile, c.limits)
  end

  test "Time@2 calendar pages and cursors bind UTC generation and selected grammar", c do
    request = request(c, "good", 1)

    time =
      Map.merge(c.time, %{
        "format" => "wotex.routines.time@2",
        "utc_generation" => "utc:1",
        "utc_low_ms" => 0,
        "utc_high_ms" => 0
      })

    legacy = %{c.time | "clock_generation" => "utc:1"}
    {:ok, page} = Adapter.page(request, time, c.limits)
    {:ok, old} = Adapter.page(request, legacy, c.limits)
    assert page.time == time
    assert hd(page.occurrences)["original"] == hd(old.occurrences)["original"]
    assert hd(page.occurrences)["event"]["clock_generation"] == "utc:1"
    assert page.next_cursor.clock_generation == "utc:1"
    assert page.next_cursor.basis_digest != old.next_cursor.basis_digest
    continued = %{request | cursor: page.next_cursor}
    assert {:ok, _} = Adapter.page(continued, %{time | "clock_generation" => "elapsed:2"}, c.limits)

    assert {:error, %Error{code: :stale_calendar_cursor}} =
             Adapter.page(continued, %{time | "utc_generation" => "utc:2"}, c.limits)

    assert {:error, %Error{code: :stale_calendar_cursor}} =
             Adapter.page(continued, legacy, c.limits)

    assert {:error, %Error{code: :stale_calendar_cursor}} =
             Adapter.page(%{request | cursor: old.next_cursor}, time, c.limits)

    program = program(c, request)
    one = hd(page.occurrences)

    assert {:ok, _} =
             Adapter.event(
               page,
               one,
               program,
               %{time | "clock_generation" => "elapsed:2"},
               c.profile,
               c.limits
             )

    assert {:error, %Error{code: :stale_temporal_projection}} =
             Adapter.event(
               page,
               one,
               program,
               %{time | "utc_generation" => "utc:2"},
               c.profile,
               c.limits
             )

    assert {:error, %Error{code: :stale_temporal_projection}} =
             Adapter.event(page, one, program, legacy, c.profile, c.limits)
  end

  test "missing Time@2 UTC basis refuses before the calendar producer is called", c do
    time = Map.merge(c.time, %{"format" => "wotex.routines.time@2", "utc_generation" => nil})
    assert Process.get({__MODULE__, :calls}, 0) == 0

    assert {:error, %Error{code: :missing_utc_basis}} =
             Adapter.page(request(c, "good", 1), time, c.limits)

    assert Process.get({__MODULE__, :calls}, 0) == 0
  end

  test "matching fractions retain their original precision at the millisecond boundary", c do
    assert {:ok, page} = Adapter.page(request(c, "milliseconds", 1), c.time, c.limits)
    assert [point] = page.occurrences
    assert point["due_ms"] == 1_791_874_800_123
    assert String.ends_with?(point["starts_at"], ".123000Z")
    assert String.ends_with?(point["nominal"], ".123")
    assert {:ok, _} = Adapter.to_map(page, c.limits)
  end

  test "the adapter checks time and ordinal independently across both ends of a page", c do
    full = request(c, "unfiltered", 3)

    query = %{
      full.query
      | "from" => "2026-10-13T07:00:00Z",
        "until" => "2026-10-15T07:00:00.000001Z"
    }

    assert {:ok, page} = Adapter.page(%{full | query: query}, c.time, c.limits)
    assert Enum.map(page.occurrences, & &1["ordinal"]) == [1, 2, 3]

    for invalid <- [
          %{full | query: %{query | "from" => "2026-10-13T07:00:00.000001Z"}},
          %{full | query: %{query | "until" => "2026-10-15T07:00:00Z"}},
          request(c, "repeated-instant", 3),
          request(c, "repeated-ordinal", 3)
        ] do
      assert {:error, %Error{code: :producer_contract_error}} =
               Adapter.page(invalid, c.time, c.limits)
    end
  end

  test "foreign producer output and faults stay typed and payload free", c do
    for {rule, expected} <- [
          {"work", :recurrence_work_bound},
          {"cursor", :stale_calendar_cursor},
          {"refuse", :recurrence_refused},
          {"missing", :producer_contract_error},
          {"improper", :producer_contract_error},
          {"hidden-digits", :producer_contract_error},
          {"shifted-fraction", :producer_contract_error},
          {"offset", :producer_contract_error},
          {"month", :producer_contract_error},
          {"extra", :producer_contract_error},
          {"throw", :producer_contract_error},
          {"exit", :producer_contract_error},
          {"wrong", :producer_contract_error},
          {"raise", :producer_contract_error},
          {"many", :producer_contract_error},
          {"bad-list", :producer_contract_error},
          {"bad-shape", :producer_contract_error},
          {"bad-coordinate", :producer_contract_error},
          {"precision", :unsupported_temporal_precision},
          {"bad-resolution", :unsupported_value},
          {"bad-cursor", :producer_contract_error}
        ] do
      assert {:error, %Error{code: ^expected}} = Adapter.page(request(c, rule, 1), c.time, c.limits)
    end

    assert {:error, %Error{code: :producer_contract_error}} =
             Adapter.page(request(c, "bad-order", 3), c.time, c.limits)
  end

  defp program(c, request) do
    source = %{
      "format" => "wotex.routines.source@1",
      "profile" => "bounded-composition@1",
      "id" => "procedure",
      "revision" => "1",
      "parameters" => %{},
      "bindings" => [],
      "trigger" => %{
        "kind" => "due",
        "schedule_id" => request.schedule["schedule_id"],
        "schedule_basis" => request.schedule["definition_digest"]
      },
      "condition" => %{"op" => "literal", "value" => true},
      "steps" => %{"id" => "observe", "kind" => "noop"},
      "overlap" => "reject",
      "run_ms" => 1000
    }

    context = %{
      "registry" => [],
      "bases" => [],
      "bindings" => %{},
      "definitions" => [],
      "arguments" => %{},
      "compiler_basis" => "sha256:" <> String.duplicate("7", 64)
    }

    {:ok, program} = Compiler.compile(source, context, c.profile, c.limits)

    program
  end

  defp request(c, rule, limit) do
    raw = %{
      "format" => "wotex.routines.schedule@1",
      "kind" => "calendar",
      "schedule_id" => "schedule:1",
      "definition_digest" => "sha256:" <> String.duplicate("0", 64),
      "late_window_ms" => 1000,
      "rule" => rule,
      "dtstart" => "2026-10-13T07:00:00Z",
      "time_zone" => "Etc/UTC",
      "time_zone_basis" => "sha256:" <> String.duplicate("6", 64),
      "producer_basis" => "sha256:" <> String.duplicate("7", 64)
    }

    {:ok, digest} = Schedule.semantic_digest(raw, c.limits)
    {:ok, schedule} = Schedule.new(%{raw | "definition_digest" => digest}, c.limits)

    {:ok, request} =
      CalendarRequest.new(
        schedule,
        %{
          "from" => "2026-10-13T00:00:00Z",
          "until" => "2026-10-17T00:00:00Z",
          "limit" => limit,
          "work_limit" => 10
        },
        Calendar.UTCOnlyTimeZoneDatabase,
        nil,
        c.limits
      )

    request
  end
end
