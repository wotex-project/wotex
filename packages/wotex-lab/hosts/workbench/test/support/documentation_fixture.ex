defmodule WotexLabWorkbench.Test.DocumentationFixture do
  @moduledoc false

  @doc "Builds a single-page site with navigation and search for reader tests."
  @spec site_fixture() :: struct()
  def site_fixture do
    content = [
      %{
        "tag" => "p",
        "attrs" => %{},
        "content" => ["Portable documentation from the release artifact."],
        "meta" => %{}
      }
    ]

    {:ok, content_digest} = DocShell.Json.Canonical.digest(content)

    page =
      struct!(DocShell.Presentation.Page,
        id: "family_docs:start",
        collection_id: "family_docs",
        document_id: "start",
        kind: "guide",
        route: "/docs/start/",
        title: "Start",
        locale: "en",
        template: :document,
        content: content,
        content_digest: content_digest,
        source_revision: String.duplicate("a", 40),
        source_path: "docs/README.md",
        source_url:
          "https://github.com/wotex-project/wotex/tree/#{String.duplicate("a", 40)}/docs/README.md",
        edit_url: "https://github.com/wotex-project/wotex/edit/main/docs/README.md",
        package_version: "0.1.0",
        status: "stable",
        tags: ["start"]
      )

    navigation =
      struct!(DocShell.Presentation.NavigationItem,
        id: page.id,
        title: page.title,
        path: page.route
      )

    search =
      struct!(DocShell.Presentation.SiteSearchEntry,
        id: "family_docs:start:page",
        page_id: page.id,
        route: page.route,
        title: page.title,
        text: "Portable documentation from the release artifact.",
        locale: "en",
        kind: "guide",
        collection: "family_docs",
        version: "0.1.0",
        status: "stable",
        tags: ["start"]
      )

    struct!(DocShell.Presentation.Site,
      schema_version: "doc-shell-site/v1",
      generation_id: "workbench-test",
      cohort_digest: "sha256:" <> String.duplicate("b", 64),
      profile: "release",
      title: "Wotex documentation",
      base_path: "/docs/",
      default_locale: "en",
      locales: ["en"],
      pages: %{page.id => page},
      routes: %{page.route => page.id},
      navigation: [navigation],
      search: [search],
      redirects: %{"/docs/" => page.route},
      metadata: %{
        "search_contract" => %{
          "schema_version" => "doc-shell-search-query/v1",
          "algorithm" => "pagefind/v1",
          "path" => "/docs-search/pagefind/pagefind.js"
        }
      }
    )
  end
end
