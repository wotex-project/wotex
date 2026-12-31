defmodule WotexLabWorkbenchWeb.DocumentationComponents do
  @moduledoc "The compact documentation shell shared by hosted and static Lab pages."

  use WotexLabWorkbenchWeb, :html

  alias Wotex.Lab.DesignSystem
  alias WotexLabWorkbench.Documentation.{PageHead, Reader}

  attr(:site, :any, default: nil)
  attr(:page, :any, default: nil)
  attr(:context, :map, default: %{})
  attr(:return_path, :string, default: "/")
  attr(:assets, :map, default: %{})

  @doc "Composes admitted DocShell content and controls within the Lab reader."
  @spec reader(map()) :: Phoenix.LiveView.Rendered.t()
  def reader(assigns) do
    controls = assigns.site != nil and Code.ensure_loaded?(PhoenixAssets.DocShell.Components)

    assigns =
      assigns
      |> assign(:reader, Reader.new(assigns.site, assigns.context))
      |> assign(:controls, controls)
      |> assign(:token_version, DesignSystem.version())
      |> assign(:head, PageHead.build(assigns.page, assigns.site))

    ~H"""
    <div
      class="wotex-lab doc-shell lab-docs"
      data-wotex-design-system={@token_version}
      data-wotex-theme="system"
      data-doc-theme="system"
      data-doc-section={section(@page)}
      data-pa-doc-shell
      data-doc-copy-icon={asset(@assets, "copy.svg", "/icons/copy.svg")}
      data-content-digest={@page && @page.content_digest}
      data-cohort-digest={@site && @site.cohort_digest}
      lang={@head.lang}
      dir={@head.dir}
    >
      <a class="doc-skip-link" href="#doc-main">Skip to documentation</a>
      <.site_header
        reader={@reader}
        available={@site != nil}
        controls={@controls}
        assets={@assets}
        return_path={@return_path}
      />
      <div class="doc-layout">
        <.sidebar :if={@controls} reader={@reader} current_route={if @page, do: @page.route, else: ""} />
        <main id="doc-main" tabindex="-1">
          <.search :if={@controls} reader={@reader} assets={@assets} />
          <.article reader={@reader} page={@page} available={@site != nil} />
          <.catalogue
            :if={@reader.api != []}
            name="api"
            title="API"
            label="API references"
            prompt="Filter API references"
          >
            <section :for={{collection, entries} <- @reader.api} data-doc-catalogue-group>
              <h2>{String.replace(collection, "_", "-")}</h2>
              <ul>
                <li :for={entry <- entries} data-doc-catalogue-item>
                  <a href={entry.route}>{entry.title}<span>{entry.version}</span></a>
                </li>
              </ul>
            </section>
          </.catalogue>
          <.catalogue
            :if={@reader.packages != []}
            name="packages"
            title="Packages"
            label="Packages"
            prompt="Filter packages"
          >
            <ul>
              <li :for={package <- @reader.packages} data-doc-catalogue-item>
                <a href={package.route}>{String.replace(package.collection_id, "_", "-")}<span>{package.package_version}</span></a>
              </li>
            </ul>
          </.catalogue>
        </main>
        <div :if={@page && @controls} class="doc-contents">
          <.shared component={:table_of_contents} arguments={%{headings: @page.headings}} />
        </div>
      </div>
    </div>
    """
  end

  attr(:reader, Reader, required: true)
  attr(:available, :boolean, required: true)
  attr(:controls, :boolean, required: true)
  attr(:assets, :map, required: true)
  attr(:return_path, :string, required: true)

  defp site_header(assigns) do
    ~H"""
    <header class="doc-site-header" data-pagefind-ignore>
      <button
        :if={@controls}
        class="doc-icon doc-mobile-nav"
        type="button"
        data-doc-nav-toggle
        aria-label="Browse documentation"
        aria-controls="doc-navigation"
        aria-expanded="false"
      ><img src={asset(@assets, "menu.svg", "/icons/menu.svg")} width="16" height="16" alt="" /></button>
      <a class="doc-brand" href={@reader.home} aria-label="WoTEx documentation"><img
        src={asset(@assets, "wotex.svg", "/brand/wotex.svg")}
        width="28"
        height="20"
        alt=""
      /><span>Docs</span></a>
      <.sections :if={@available} reader={@reader} class="doc-primary-nav" />
      <button
        :if={@controls}
        class="doc-search-trigger"
        type="button"
        data-doc-search-open
        aria-label="Search documentation"
        aria-keyshortcuts="Control+k Meta+k"
      ><img src={asset(@assets, "search.svg", "/icons/search.svg")} width="16" height="16" alt="" /><span>Search documentation</span><kbd>⌘ K</kbd></button>
      <a class="doc-return" href={@return_path} aria-label="Return to workbench"><span>Return to workbench</span><img
        src={asset(@assets, "arrow-up-right.svg", "/icons/arrow-up-right.svg")}
        width="14"
        height="14"
        alt=""
      /></a>
    </header>
    """
  end

  attr(:reader, Reader, required: true)
  attr(:class, :string, required: true)

  defp sections(assigns) do
    ~H"""
    <nav class={@class} aria-label="Documentation sections">
      <a href={@reader.home}>Guides</a><a
        :if={@reader.api != []}
        href="#doc-api"
        data-doc-index="api"
      >API</a><a :if={@reader.packages != []} href="#doc-packages" data-doc-index="packages">Packages</a>
    </nav>
    """
  end

  attr(:reader, Reader, required: true)
  attr(:current_route, :string, required: true)

  defp sidebar(assigns) do
    ~H"""
    <aside
      id="doc-navigation"
      class="doc-sidebar"
      aria-label="Documentation navigation"
      data-doc-nav
    >
      <details class="doc-native-navigation">
        <summary>Browse documentation</summary>
        <.sections reader={@reader} class="doc-drawer-sections" />
        <.shared
          component={:navigation}
          arguments={%{items: @reader.navigation, current_route: @current_route}}
        />
      </details>
      <details class="doc-reader-settings">
        <summary>Appearance</summary><div role="group" aria-label="Reader theme">
          <button
            :for={theme <- ~w(system light dark contrast)}
            type="button"
            data-doc-theme-value={theme}
          >{String.capitalize(theme)}</button>
        </div>
      </details>
    </aside>
    """
  end

  attr(:reader, Reader, required: true)
  attr(:assets, :map, required: true)

  defp search(assigns) do
    ~H"""
    <.shared
      component={:search}
      arguments={
        %{search: @reader.search, presentation: :inline, trigger: false, filter_values: @reader.filters}
      }
    >
      <:header>
        <header class="doc-search-heading">
          <h1>Search</h1><button
            class="doc-icon"
            type="button"
            data-doc-search-close
            aria-label="Close search"
          ><img src={asset(@assets, "x.svg", "/icons/x.svg")} width="16" height="16" alt="" /></button>
        </header>
      </:header>
      <:controls>
        <div class="doc-search-scopes" role="group" aria-label="Search in">
          <button
            :for={
              {label, value} <- [
                {"All docs", ""},
                {"Guides", "scope:guide"},
                {"API", "scope:api"},
                {"Packages", "scope:package"}
              ]
            }
            type="button"
            data-doc-search-scope={value}
            aria-pressed={value == ""}
          >{label}</button>
        </div>
      </:controls>
    </.shared>
    """
  end

  attr(:reader, Reader, required: true)
  attr(:page, :any, required: true)
  attr(:available, :boolean, required: true)

  defp article(assigns) do
    {title_content, content} = content(assigns.page)
    assigns = assign(assigns, title_content: title_content, content: content)

    ~H"""
    <div class="doc-reader-content" data-pagefind-body={@page != nil}>
      <.shared :if={@page} component={:breadcrumbs} arguments={%{items: @page.breadcrumbs}} />
      <header :if={@page} class="doc-page-header">
        {@title_content}
        <h1 :if={!@title_content}>{@page.title}</h1><p :if={@page.description}>
          {@page.description}
        </p><span class="doc-page-version">{@page.package_version}</span>
      </header>
      <details :if={@page && @page.headings != []} class="doc-inline-contents">
        <summary>On this page</summary><.shared
          component={:table_of_contents}
          arguments={%{headings: @page.headings}}
        />
      </details>
      <article :if={@page}>{@content}</article>
      <h1 :if={!@page}>{if @available, do: "Page not found", else: "Documentation unavailable"}</h1>
      <a :if={@available && !@page} href={@reader.home}>Documentation home</a>
      <.shared
        :if={@page}
        component={:reading_flow}
        arguments={%{previous: @page.previous, next: @page.next}}
      />
      <.shared :if={@page} component={:provenance} arguments={%{page: @page}} />
    </div>
    """
  end

  attr(:name, :string, required: true)
  attr(:title, :string, required: true)
  attr(:label, :string, required: true)
  attr(:prompt, :string, required: true)
  slot(:inner_block, required: true)

  defp catalogue(assigns) do
    ~H"""
    <details class="doc-catalogue" data-doc-catalogue={@name} data-pagefind-ignore>
      <summary>{@title}</summary><section id={"doc-#{@name}"} aria-label={@label}>
        <h1 tabindex="-1">{@title}</h1>
        <label class="doc-catalogue-filter">{@prompt}<input
          type="search"
          data-doc-catalogue-filter={@name}
          autocomplete="off"
        /></label>
        <p role="status" data-doc-catalogue-status></p>
        {render_slot(@inner_block)}
      </section>
    </details>
    """
  end

  attr(:component, :atom, required: true)
  attr(:arguments, :map, required: true)
  slot(:header)
  slot(:controls)

  defp shared(assigns) do
    arguments = Map.put(assigns.arguments, :__changed__, nil)

    arguments =
      if assigns.component == :search,
        do: Map.merge(arguments, %{header: assigns.header, controls: assigns.controls}),
        else: arguments

    :erlang.apply(PhoenixAssets.DocShell.Components, assigns.component, [arguments])
  end

  defp content(nil), do: {nil, nil}

  defp content(%{content: [%{"tag" => "h1", "content" => children} = heading | rest]} = page) do
    if String.trim(plain_text(children)) == String.trim(page.title),
      do: {render_ast([heading]), render_ast(rest)},
      else: {nil, render_ast(page.content)}
  end

  defp content(page) do
    {nil, render_ast(page.content)}
  end

  defp render_ast(nodes) do
    if Code.ensure_loaded?(PhoenixAssets.DocShell.Ast),
      do: :erlang.apply(PhoenixAssets.DocShell.Ast, :render, [nodes])
  end

  defp plain_text(nodes) do
    Enum.map_join(nodes, fn
      text when is_binary(text) -> text
      %{"content" => children} -> plain_text(children)
      _ -> ""
    end)
  end

  defp section(nil), do: "guides"
  defp section(%{kind: kind}) when kind in ["module", "openapi"], do: "api"
  defp section(page), do: if("scope:package" in page.tags, do: "packages", else: "guides")

  defp asset(assets, name, fallback), do: Map.get(assets, name, fallback)
end
