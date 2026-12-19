defmodule WotexLabWorkbench.Documentation.SearchAdapterTest do
  @moduledoc false

  use ExUnit.Case, async: true

  @tag :tmp_dir
  test "a fresh workspace can survive three occupied names without touching the other builds", %{
    tmp_dir: tmp
  } do
    # The pinned renderer numbers directories per VM. Keep both its counter and
    # temporary root private to this test, even when other builds run in parallel.
    args = [
      "--erl",
      "+S 2:2",
      "-pa",
      Path.expand(Path.join(Mix.Project.build_path(), "lib/*/ebin")),
      "-e",
      collision_check(),
      "--",
      tmp,
      Path.expand("node_modules/.bin/pagefind")
    ]

    {output, status} =
      System.cmd("elixir", args, env: [{"TMPDIR", tmp}], stderr_to_stdout: true)

    assert status == 0, output
  end

  defp collision_check do
    ~S"""
    alias WotexLabWorkbench.Documentation.SearchAdapter
    [root, executable] = System.argv()
    ^root = System.tmp_dir!()

    records = [%DocShell.Presentation.SiteSearchEntry{
      id: "one", page_id: "one", route: "/docs/start/", title: "Start", text: "Hello",
      locale: "en", kind: "guide", collection: "family_docs", version: "0.1.0"
    }]

    build = fn count ->
      token = System.unique_integer([:positive, :monotonic])

      markers =
        for n <- (token + 1)..(token + count) do
          path = Path.join(root, "phoenix-assets-pagefind-" <> Integer.to_string(n, 36))
          File.mkdir!(path)
          marker = Path.join(path, "in-use")
          File.write!(marker, "other build")
          marker
        end

      result = SearchAdapter.build(records, executable: executable)
      for marker <- markers, do: "other build" = File.read!(marker)
      result
    end

    {:ok, output} = build.(3)
    %{"search-records.json" => "sha256:" <> _, "pagefind/pagefind.js" => "sha256:" <> _} =
      output.contract["digests"]

    {:error, :eexist} = build.(4)
    """
  end
end
