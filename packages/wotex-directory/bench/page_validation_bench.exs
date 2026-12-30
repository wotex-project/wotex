Code.require_file("support/things.exs", __DIR__)
Code.require_file("support/snapshot_ports.exs", __DIR__)

alias Wotex.Directory.Bench.{SnapshotPorts, Things}
alias Wotex.Directory.{Error, Page, Query}

now = ~U[2026-01-01 00:00:00Z]
{:ok, query} = Query.new(limit: 200)

entries =
  1..201
  |> Enum.map(fn index ->
    index
    |> Things.identifier()
    |> Things.thing_description(4)
    |> SnapshotPorts.entry()
  end)
  |> Enum.sort_by(& &1.identifier)

page = %Page{entries: Enum.take(entries, 200), collection_revision: "r1"}
oversize = %{page | entries: entries}
duplicate = %{page | entries: List.replace_at(page.entries, -1, hd(entries))}

Benchee.run(
  %{
    "validate full page" => fn -> :ok = Page.validate(page, query, now) end,
    "reject one excess entry" => fn ->
      {:error, %Error{code: :invalid_page}} = Page.validate(oversize, query, now)
    end,
    "reject repeated identifier at end" => fn ->
      {:error, %Error{code: :invalid_page}} = Page.validate(duplicate, query, now)
    end
  },
  warmup: 1,
  time: 4,
  memory_time: 1,
  reduction_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/page_validation.md",
     title: "# Directory page validation",
     description: """
     `Wotex.Directory.Page.validate/3` checks the reply to a request for 200 entries.
     Each entry has four Properties. Valid pages require full Thing Description
     validation. A length or ordering failure stops at the structural check.
     This measures validation of an existing reply and excludes repository work.
     """}
  ]
)
