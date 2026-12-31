defmodule WotexLabWorkbenchWeb.DocumentationLiveTest do
  @moduledoc false

  use WotexLabWorkbenchWeb.ConnCase, async: false

  import WotexLabWorkbench.Test.DocumentationFixture

  describe "the installed documentation renderer" do
    alias WotexLabWorkbench.{Documentation, Sessions}
    alias WotexLabWorkbenchWeb.Plugs.SessionToken

    setup do
      previous = Application.get_env(:wotex_lab_workbench, :documentation_site)
      previous_search = Application.get_env(:wotex_lab_workbench, :documentation_search_root)
      search_root = temporary_search_root()
      Application.put_env(:wotex_lab_workbench, :documentation_site, site_fixture())
      Application.put_env(:wotex_lab_workbench, :documentation_search_root, search_root)

      on_exit(fn ->
        File.rm_rf!(search_root)

        if previous,
          do: Application.put_env(:wotex_lab_workbench, :documentation_site, previous),
          else: Application.delete_env(:wotex_lab_workbench, :documentation_site)

        if previous_search,
          do:
            Application.put_env(:wotex_lab_workbench, :documentation_search_root, previous_search),
          else: Application.delete_env(:wotex_lab_workbench, :documentation_search_root)
      end)

      :ok
    end

    test "public documentation renders the shared site without allocating Lab state", %{conn: conn} do
      before = Sessions.count()
      conn = get(conn, "/docs/start/")
      html = html_response(conn, 200)

      assert html =~ "WoTEx documentation"
      assert html =~ ~s(<html lang="en" dir="ltr")
      assert html =~ "<title>Start · Wotex documentation</title>"
      assert html =~ "Portable documentation from the release artifact."
      assert html =~ "data-cohort-digest=\"sha256:"
      assert html =~ "data-pa-doc-shell"
      assert html =~ "Skip to documentation"
      assert html =~ "data-doc-search-contract="
      assert html =~ ~s(data-doc-search-records="W10=")
      assert html =~ "lab-docs"
      assert html =~ ~s(data-doc-search-presentation="inline")
      assert html =~ ~s(src="/brand/wotex.svg")
      assert html =~ ~s(aria-label="Return to workbench")

      for name <- ~w(doc-shell.css documentation.css doc-shell-browser.js) do
        assert {:ok, _, _, "sha256:" <> digest} = Documentation.asset(name)
        assert html =~ "/docs-assets/#{name}?v=#{digest}"
      end

      refute html =~ "<dialog"
      assert Sessions.count() == before
      assert get_session(conn, SessionToken.key()) == nil
      refute html =~ "Start disposable room"
    end

    test "hosted and static reader share chrome, facets and local product assets", %{conn: conn} do
      {:ok, site, page, context} = Documentation.fetch_route("/docs/start/")
      {:ok, assets} = Documentation.StaticRenderer.assets(site, [])
      paths = Map.new(assets, &{&1.path, "/docs/assets/" <> &1.path})
      context = Map.put(context, :assets, paths)
      assert {:ok, rendered} = Documentation.StaticRenderer.render_page(page, context)
      static = IO.iodata_to_binary(rendered)

      hosted =
        conn
        |> get("/docs/start/")
        |> html_response(200)

      for text <- [
            "<title>Start · Wotex documentation</title>",
            "Skip to documentation",
            "Search documentation",
            "Return to workbench",
            "Portable documentation from the release artifact."
          ] do
        assert static =~ text
        assert hosted =~ text
      end

      assert static =~ ~s(data-doc-search-filter="kind")
      assert static =~ ~s(data-doc-search-records="W10=")
      assert static =~ ~s(src="/docs/assets/wotex.svg")
      assert static =~ ~s(href="/docs/assets/documentation.css")
      assert static =~ ~s(src="/docs/assets/documentation.js")
      refute static =~ "<dialog"

      assert Enum.find(assets, &(&1.path == "documentation.css")).bytes ==
               File.read!(
                 Application.app_dir(:wotex_lab_workbench, "priv/static/css/documentation.css")
               )
    end

    test "the title distinguishes guides and API members with identical names" do
      site = site_fixture()
      page = Map.fetch!(site.pages, "family_docs:start")
      title = fn page -> Documentation.PageHead.build(page, site).title end

      assert title.(%{page | title: "WoTEx documentation"}) == "WoTEx documentation"

      assert title.(%{page | title: "Wotex", kind: "module"}) ==
               "Wotex · module · Wotex documentation"

      for source <- ~w(wotex wotex-runtime) do
        guide = %{page | title: "Security Policy", metadata: %{"source" => source}}
        assert title.(guide) == "Security Policy · #{source} · Wotex documentation"
      end

      for kind <- ~w(type function) do
        member = %{"api_member" => %{"module" => "Wotex.ThingDescription", "kind" => kind}}
        api = %{page | title: "schema_info/0", kind: kind, metadata: member}

        assert title.(api) ==
                 "schema_info/0 · #{kind} in Wotex.ThingDescription · Wotex documentation"
      end

      assert %{lang: "ar-EG", dir: "rtl"} =
               Documentation.PageHead.build(%{page | locale: "ar-EG"}, site)
    end

    test "a mounted page leaves other pages and build inputs out of the socket" do
      site = site_fixture()
      site = put_in(site.metadata["search_contract"]["digests"], %{"large-file" => "build-only"})
      Application.put_env(:wotex_lab_workbench, :documentation_site, site)

      for {path, page} <- [{"start", site.pages["family_docs:start"]}, {"absent", nil}] do
        assert {:ok, socket} =
                 WotexLabWorkbenchWeb.DocumentationLive.mount(
                   %{"path" => [path]},
                   %{},
                   %Phoenix.LiveView.Socket{}
                 )

        assert socket.assigns.page == page
        refute Map.has_key?(socket.assigns, :context)
        reader = socket.assigns.site
        refute Map.has_key?(reader, :pages)
        refute Map.has_key?(reader, :routes)
        assert reader.search["records"] == []
        assert reader.search["contract"]["algorithm"] == "pagefind/v1"
        refute Map.has_key?(reader.search["contract"], "digests")
      end
    end

    test "reader titles escape article and site text once in both documents", %{conn: conn} do
      site =
        site_fixture()
        |> Map.put(:title, "Lab & API")
        |> update_in([Access.key!(:pages), "family_docs:start"], &%{&1 | title: "Read <T> & write"})

      Application.put_env(:wotex_lab_workbench, :documentation_site, site)
      {:ok, _, page, context} = Documentation.fetch_route("/docs/start/")
      {:ok, assets} = Documentation.StaticRenderer.assets(site, [])
      paths = Map.new(assets, &{&1.path, "/docs/assets/" <> &1.path})
      context = Map.put(context, :assets, paths)
      {:ok, rendered} = Documentation.StaticRenderer.render_page(page, context)
      hosted = html_response(get(conn, "/docs/start/"), 200)

      for html <- [IO.iodata_to_binary(rendered), hosted] do
        assert html =~ "<title>Read &lt;T&gt; &amp; write · Lab &amp; API</title>"
      end
    end

    test "built and missing pages retain the session's exact workbench return route", %{conn: conn} do
      conn = get(conn, "/")
      token = get_session(conn, SessionToken.key())
      on_exit(fn -> Sessions.revoke(token) end)
      path = "/experiments?experiment=window_anomaly"
      {:ok, view, _} = live(recycle(conn), path)
      render_hook(view, "open_documentation", %{})
      assert_redirect(view, "/docs/start/")

      conn =
        conn
        |> recycle()
        |> get("/docs/start/")

      assert html_response(conn, 200) =~ ~s(href="#{path}")
      missing = get(recycle(conn), "/docs/not-present/")
      assert html_response(missing, 200) =~ ~s(href="#{path}")
      assert {:ok, %{path: ^path}} = Sessions.presentation(token, :read)
    end

    test "a source title appears once and keeps its original heading anchor", %{conn: conn} do
      site = site_fixture()
      page = site.pages["family_docs:start"]

      heading = %{
        "tag" => "h1",
        "attrs" => %{"id" => "source-title"},
        "content" => ["Start"],
        "meta" => %{}
      }

      content = [heading | page.content]
      {:ok, content_digest} = DocShell.Json.Canonical.digest(content)
      page = %{page | content: content, content_digest: content_digest}

      Application.put_env(:wotex_lab_workbench, :documentation_site, %{
        site
        | pages: %{page.id => page}
      })

      html =
        conn
        |> get("/docs/start/")
        |> html_response(200)

      assert length(Regex.scan(~r/<h1[^>]*>Start<\/h1>/, html)) == 1
      assert html =~ ~s(<h1 id="source-title">Start</h1>)
      assert html =~ ~s(data-content-digest="#{content_digest}")
    end

    test "root redirect, not-found shell and local shared assets remain public", %{conn: conn} do
      root = get(conn, "/docs")
      assert redirected_to(root, 302) == "/docs/start/"

      missing = get(recycle(root), "/docs/not-present/")
      assert html_response(missing, 200) =~ "<title>Page not found · Wotex documentation</title>"

      css = get(recycle(missing), "/docs-assets/doc-shell.css")
      assert response(css, 200) =~ ".doc-shell"
      assert get_resp_header(css, "content-type") |> hd() =~ "text/css"
      assert get_resp_header(css, "etag") |> hd() =~ ~r/sha256:[0-9a-f]{64}/
      assert get_resp_header(css, "cache-control") == ["public, max-age=0, must-revalidate"]

      browser = get(recycle(css), "/docs-assets/doc-shell-browser.js")
      assert response(browser, 200) =~ "data-doc-search"
      refute response(browser, 200) =~ "sourceMappingURL"

      pagefind = get(recycle(browser), "/docs-search/pagefind/pagefind.js")
      assert response(pagefind, 200) == "export const search = () => []"
      assert get_resp_header(pagefind, "content-type") |> hd() =~ "text/javascript"
      assert get_resp_header(pagefind, "cache-control") == ["public, max-age=0, must-revalidate"]

      assert get(recycle(pagefind), "/docs-search/../site.etf").status == 404
    end

    defp temporary_search_root do
      root =
        Path.join(
          System.tmp_dir!(),
          "wotex-documentation-search-" <>
            Base.url_encode64(:crypto.strong_rand_bytes(12), padding: false)
        )

      File.mkdir_p!(Path.join(root, "pagefind"))
      File.write!(Path.join(root, "pagefind/pagefind.js"), "export const search = () => []")
      root
    end
  end
end
