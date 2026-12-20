defmodule WotexLabWorkbench.Documentation.PublicationTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias WotexLabWorkbench.Documentation.{DesignContract, Publication}
  alias WotexLabWorkbench.Test.DocumentationServer

  test "combines separately manifested trees at root and repository subpaths" do
    for {base_path, storybook_base} <- [
          {"/docs/", "/design-system/"},
          {"/wotex/docs/", "/wotex/design-system/"}
        ] do
      root = temporary_path("publication-fixture")
      docs = Path.join(root, "docs")
      storybook = Path.join(root, "storybook")
      destination = Path.join(root, "public")
      File.mkdir_p!(destination)
      File.write!(Path.join(destination, "preceding-publication"), "complete")
      fixture_docs(docs, base_path)
      fixture_storybook(storybook, storybook_base)
      on_exit(fn -> File.rm_rf(root) end)

      assert {:ok, published} =
               Publication.publish(
                 %{documentation: docs, storybook: storybook},
                 destination: destination,
                 base_path: base_path
               )

      storybook_relative = String.trim(storybook_base, "/")
      docs_relative = String.trim(base_path, "/")

      assert File.regular?(Path.join([destination, docs_relative, "start", "index.html"]))
      assert File.regular?(Path.join([destination, storybook_relative, "index.html"]))
      assert File.regular?(Path.join(destination, "publication-manifest.json"))
      refute File.exists?(Path.join(destination, "preceding-publication"))
      assert published.manifest["documentation_base_path"] == base_path
      assert published.manifest["storybook_base_path"] == storybook_base
      assert published.manifest["output_digest"] =~ ~r/\Asha256:[0-9a-f]{64}\z/
    end
  end

  for {prefix, label} <- [{"", "root"}, {"/wotex", "repository subpath"}] do
    @tag :tmp_dir
    test "serves both indexes and their own assets over HTTP at the #{label}", %{tmp_dir: root} do
      base = unquote(prefix) <> "/docs/"
      design = unquote(prefix) <> "/design-system/"
      docs = Path.join(root, "docs")
      storybook = Path.join(root, "storybook")
      site = Path.join(root, "public")
      fixture_docs(docs, base)
      fixture_storybook(storybook, design)

      assert {:ok, _} =
               Publication.publish(
                 %{documentation: docs, storybook: storybook},
                 destination: site,
                 base_path: base
               )

      server =
        start_supervised!(
          {Bandit,
           plug: {DocumentationServer, site}, ip: {127, 0, 0, 1}, port: 0, startup_log: false}
        )

      assert {:ok, {{127, 0, 0, 1}, port}} = ThousandIsland.listener_info(server)

      for {route, status, expected} <- [
            {base <> "start/", 200, "docs"},
            {design, 200, "storybook"},
            {base <> "assets/app.js", 200, "reader asset"},
            {design <> "assets/app.js", 200, "component asset"},
            {base <> "design-system/", 404, "absent"},
            {"/assets/app.js", 404, "absent"}
          ] do
        response =
          Req.get!("http://127.0.0.1:#{port}" <> route,
            redirect: false,
            retry: false,
            decode_body: false,
            receive_timeout: 2_000
          )

        assert {response.status, response.body} == {status, expected}
      end
    end
  end

  test "a failed documentation or Storybook preflight retains the preceding publication" do
    root = temporary_path("publication-rollback")
    docs = Path.join(root, "docs")
    storybook = Path.join(root, "storybook")
    destination = Path.join(root, "public")
    File.mkdir_p!(destination)
    File.write!(Path.join(destination, "preceding-publication"), "complete")
    fixture_docs(docs, "/wotex/docs/")
    fixture_storybook(storybook, "/wotex/design-system/")
    File.mkdir_p!(Path.join(docs, "wotex/design-system"))
    File.write!(Path.join(docs, "wotex/design-system/index.html"), "collision")
    on_exit(fn -> File.rm_rf(root) end)

    assert {:error, {:documentation_storybook_collision, ["wotex/design-system/index.html"]}} =
             Publication.publish(
               %{documentation: docs, storybook: storybook},
               destination: destination,
               base_path: "/wotex/docs/"
             )

    assert File.read!(Path.join(destination, "preceding-publication")) == "complete"
    refute File.exists?(Path.join(destination, "publication-manifest.json"))

    File.write!(Path.join(docs, "site-manifest.json"), "not-json")

    assert {:error, {:invalid_publication_manifest, "site-manifest.json", _}} =
             Publication.publish(
               %{documentation: docs, storybook: storybook},
               destination: destination,
               base_path: "/wotex/docs/"
             )

    assert File.read!(Path.join(destination, "preceding-publication")) == "complete"
  end

  @tag :tmp_dir
  test "a changed producer file cannot replace the last complete publication", %{tmp_dir: root} do
    docs = Path.join(root, "docs")
    storybook = Path.join(root, "storybook")
    destination = Path.join(root, "public")
    fixture_docs(docs, "/docs/")
    fixture_storybook(storybook, "/design-system/")
    [search] = Path.wildcard(Path.join(docs, ".wotex/search/*/pagefind/pagefind.js"))

    for path <- [
          Path.join(docs, "docs/start/index.html"),
          Path.join(docs, "docs/pagefind/pagefind.js"),
          search,
          Path.join(docs, ".wotex/site.etf"),
          Path.join(docs, ".wotex/cohort.json"),
          Path.join(storybook, "assets/app.js"),
          Path.join(storybook, "index.json")
        ] do
      original = File.read!(path)
      File.write!(path, :binary.copy("x", byte_size(original)))
      assert_retained(docs, storybook, destination)
      File.write!(path, original)
      File.rm!(path)
      assert_retained(docs, storybook, destination)
      File.write!(path, original)
    end

    for source <- [docs, storybook] do
      File.write!(Path.join(source, "unlisted.txt"), "extra")
      assert_retained(docs, storybook, destination)
      File.rm!(Path.join(source, "unlisted.txt"))
    end
  end

  @tag :tmp_dir
  test "preflight binds routes, indexed bytes, producer counts and design identity", %{
    tmp_dir: root
  } do
    docs = Path.join(root, "docs")
    storybook = Path.join(root, "storybook")
    destination = Path.join(root, "public")
    manifest = fixture_docs(docs, "/docs/")
    stories = fixture_storybook(storybook, "/design-system/")
    [route] = manifest["routes"]
    [entry | rest] = manifest["files"]

    for invalid <- [
          Map.delete(manifest, "files"),
          Map.put(manifest, "routes", [route, route]),
          Map.put(manifest, "routes", [%{route | "file" => entry["path"]}]),
          Map.put(manifest, "files", [entry | manifest["files"]]),
          Map.put(manifest, "files", [%{entry | "size" => entry["size"] + 1} | rest]),
          Map.put(manifest, "files", [%{entry | "path" => "../outside"} | rest]),
          put_in(manifest, ["search", "digests", "pagefind/pagefind.js"], digest("other")),
          Map.put(manifest, "cohort_digest", digest("other")),
          Map.put(manifest, "generation_id", "other")
        ] do
      write_manifest(docs, invalid)
      assert_retained(docs, storybook, destination)
    end

    write_manifest(docs, manifest)

    for {key, value} <- [
          {"design_system", %{}},
          {"output_digest_algorithm", "unknown"},
          {"file_count", stories["file_count"] + 1},
          {"story_count", 2},
          {"source_revision", "main"}
        ] do
      bytes = JSON.encode!(Map.put(stories, key, value))
      write_file(storybook, "storybook-manifest.json", bytes)
      assert_retained(docs, storybook, destination)
    end
  end

  @tag :tmp_dir
  test "a large route table must describe real files, even when its digest matches", %{
    tmp_dir: root
  } do
    docs = Path.join(root, "docs")
    storybook = Path.join(root, "storybook")
    manifest = fixture_docs(docs, "/docs/")
    fixture_storybook(storybook, "/design-system/")

    routes =
      for index <- 1..16_000 do
        route = "/docs/wotex_lab/modules/documentation/publication/member-#{index}/"

        %{
          "id" => "wotex_lab:documentation/publication/member-#{index}",
          "route" => route,
          "file" => String.trim_leading(route, "/") <> "index.html",
          "content_digest" => digest("page")
        }
      end

    write_manifest(docs, %{manifest | "routes" => routes})
    assert File.stat!(Path.join(docs, "site-manifest.json")).size > 4_194_304
    assert_retained(docs, storybook, Path.join(root, "public"))
  end

  @tag :tmp_dir
  test "ambiguous manifests and unsafe output locations cannot replace a site", %{tmp_dir: root} do
    docs = Path.join(root, "docs")
    storybook = Path.join(root, "storybook")
    destination = Path.join(root, "public")
    fixture_docs(docs, "/docs/")
    fixture_storybook(storybook, "/design-system/")
    sources = %{documentation: docs, storybook: storybook}

    for file <- [
          Path.join(docs, "site-manifest.json"),
          Path.join(docs, ".wotex/hosted-site.json"),
          Path.join(storybook, "storybook-manifest.json")
        ] do
      original = File.read!(file)
      File.write!(file, String.replace_prefix(original, "{", ~s({"schema_version":"ambiguous",)))
      assert_retained(docs, storybook, destination)
      File.write!(file, original)
    end

    for base <- ["/../docs/", "/a/./docs/"] do
      assert {:error, {:invalid_documentation_publication_base, ^base}} =
               Publication.publish(sources, destination: destination, base_path: base)
    end

    alias_path = Path.join(root, "alias")
    File.ln_s!(destination, alias_path)

    assert {:error, {:invalid_existing_documentation_publication, ^alias_path}} =
             Publication.publish(sources, destination: alias_path)

    assert File.ls!(destination) == ["preceding-publication"]
  end

  defp assert_retained(docs, storybook, destination) do
    write_file(destination, "preceding-publication", "complete")

    assert {:error, _} =
             Publication.publish(%{documentation: docs, storybook: storybook},
               destination: destination,
               base_path: "/docs/"
             )

    assert File.ls!(destination) == ["preceding-publication"]
    assert File.read!(Path.join(destination, "preceding-publication")) == "complete"
    assert Path.wildcard(Path.join(Path.dirname(destination), ".wotex-documentation-stage-*")) == []
  end

  test "a full documentation manifest uses the producer's per-file ceiling" do
    root = temporary_path("publication-large-manifest")
    docs = Path.join(root, "docs")
    storybook = Path.join(root, "storybook")
    destination = Path.join(root, "public")
    fixture_storybook(storybook, "/design-system/")
    on_exit(fn -> File.rm_rf(root) end)

    # Keep the byte ceiling test independent of the number of filesystem
    # entries. The content digest covers the canonical JSON value.
    manifest = fixture_docs(docs, "/docs/")
    bytes = String.duplicate(" ", 4_194_304) <> JSON.encode!(manifest)
    write_file(docs, "site-manifest.json", bytes)
    {:ok, limits} = DocShell.Presentation.Limits.new()
    assert byte_size(bytes) > 4_194_304
    assert byte_size(bytes) < limits.max_file_bytes

    assert {:ok, published} =
             Publication.publish(
               %{documentation: docs, storybook: storybook},
               destination: destination,
               base_path: "/docs/"
             )

    assert published.documentation_manifest == manifest
    assert File.read!(Path.join(destination, "site-manifest.json")) == bytes
  end

  @tag :reference_large_file
  test "oversized producer manifests leave the preceding publication intact" do
    {:ok, limits} = DocShell.Presentation.Limits.new()

    for {name, maximum} <- [
          {"site-manifest.json", limits.max_file_bytes},
          {"storybook-manifest.json", 4_194_304}
        ] do
      root = temporary_path("publication-manifest-ceiling")
      docs = Path.join(root, "docs")
      storybook = Path.join(root, "storybook")
      destination = Path.join(root, "public")
      fixture_docs(docs, "/docs/")
      fixture_storybook(storybook, "/design-system/")
      File.mkdir!(destination)
      File.write!(Path.join(destination, "preceding-publication"), "complete")
      on_exit(fn -> File.rm_rf(root) end)

      source = if name == "site-manifest.json", do: docs, else: storybook

      File.open!(Path.join(source, name), [:write, :binary], fn file ->
        {:ok, ^maximum} = :file.position(file, maximum)
        IO.binwrite(file, "}")
      end)

      assert {:error, {:invalid_publication_manifest, ^name}} =
               Publication.publish(
                 %{documentation: docs, storybook: storybook},
                 destination: destination,
                 base_path: "/docs/"
               )

      assert File.read!(Path.join(destination, "preceding-publication")) == "complete"
      refute File.exists?(Path.join(destination, "publication-manifest.json"))
    end
  end

  @tag :tmp_dir
  test "release staging admits only the pinned built-in reader", %{tmp_dir: root} do
    source = Path.join(root, "docs")
    output = Path.join(root, "staged")
    fixture_docs(source, "/docs/")
    pin = digest(File.read!(Path.join(source, ".wotex/hosted-site.json")))

    assert :ok = Publication.stage_release(source, output, pin)
    assert File.ls!(output) == [".wotex"]
    assert File.read!(Path.join(output, ".wotex/site.etf")) == "hosted site"
    assert File.read!(Path.join(output, ".wotex/cohort.json")) == "{}"
    assert digest(File.read!(Path.join(output, ".wotex/hosted-site.json"))) == pin
    [script] = Path.wildcard(Path.join(output, ".wotex/search/*/pagefind/pagefind.js"))
    assert File.read!(script) == "index"

    File.write!(script, "preceding")
    assert {:error, :eexist} = Publication.stage_release(source, output, pin)
    assert File.read!(script) == "preceding"
  end

  @tag :tmp_dir
  test "release staging refuses a changed manifest, hidden bytes or symlink", %{tmp_dir: root} do
    source = Path.join(root, "docs")
    output = Path.join(root, "staged")
    fixture_docs(source, "/docs/")
    host = Path.join(source, ".wotex/hosted-site.json")
    pin = digest(File.read!(host))
    [script] = Path.wildcard(Path.join(source, ".wotex/search/*/pagefind/pagefind.js"))

    names = ~w(site-manifest.json .wotex/hosted-site.json .wotex/site.etf .wotex/cohort.json)

    for name <- [Path.relative_to(script, source) | names] do
      file = Path.join(source, name)
      original = File.read!(file)
      File.write!(file, "changed")
      assert {:error, _} = Publication.stage_release(source, output, pin)
      refute File.exists?(output)
      File.write!(file, original)
    end

    entry = Path.join(source, ".wotex/unlisted")
    File.write!(entry, "surprise")
    assert {:error, _} = Publication.stage_release(source, output, pin)
    refute File.exists?(output)
    File.rm!(entry)
    File.rm!(script)
    File.ln_s!(Path.join(source, "docs/pagefind/pagefind.js"), script)
    assert {:error, _} = Publication.stage_release(source, output, pin)
    refute File.exists?(output)
  end

  @tag :tmp_dir
  test "release staging needs the root release profile, absolute paths and an independent pin",
       %{tmp_dir: root} do
    source = Path.join(root, "docs")
    output = Path.join(root, "staged")
    host = Path.join(source, ".wotex/hosted-site.json")
    fixture_docs(source, "/wotex/docs/")
    pin = digest(File.read!(host))
    assert {:error, _} = Publication.stage_release(source, output, pin)

    manifest = fixture_docs(source, "/docs/")
    write_manifest(source, %{manifest | "profile" => "rolling"})
    assert {:error, _} = Publication.stage_release(source, output, digest(File.read!(host)))
    fixture_docs(source, "/docs/")

    for bad_pin <- [pin, nil, "", "sha256:wrong"] do
      assert {:error, _} = Publication.stage_release(source, output, bad_pin)
    end

    current = digest(File.read!(host))
    assert {:error, _} = Publication.stage_release("docs", output, current)
    assert {:error, _} = Publication.stage_release(source, "staged", current)
    refute File.exists?(output)
  end

  defp fixture_docs(root, base_path) do
    prefix = String.trim(base_path, "/")
    relative = prefix <> "/pagefind/pagefind.js"
    digests = %{"pagefind/pagefind.js" => digest("index")}
    {:ok, "sha256:" <> namespace} = DocShell.Json.Canonical.digest(digests)

    routes =
      [
        %{
          "id" => "lab:start",
          "route" => base_path <> "start/",
          "file" => prefix <> "/start/index.html",
          "content_digest" => digest("page")
        }
      ]

    files =
      for {path, bytes} <- [
            {"404.html", "absent"},
            {"robots.txt", ""},
            {relative, "index"},
            {prefix <> "/assets/app.js", "reader asset"}
            | Enum.map(routes, &{&1["file"], "docs"})
          ] do
        write_file(root, path, bytes)
        %{"path" => path, "digest" => digest(bytes), "size" => byte_size(bytes)}
      end

    manifest = %{
      "schema_version" => "doc-shell-static-site/v1",
      "manifest_file" => "site-manifest.json",
      "base_path" => base_path,
      "generation_id" => "publication-test",
      "profile" => "release",
      "cohort_digest" => digest("cohort"),
      "routes" => routes,
      "redirects" => [],
      "files" => files,
      "search" => %{"digests" => digests, "path" => "/" <> relative}
    }

    write_file(root, ".wotex/site.etf", "hosted site")
    write_file(root, ".wotex/cohort.json", "{}")
    write_file(root, ".wotex/search/#{namespace}/pagefind/pagefind.js", "index")
    write_manifest(root, manifest)
    manifest
  end

  defp write_manifest(root, manifest) do
    {:ok, design} = DesignContract.current()
    {:ok, static_digest} = DocShell.Json.Canonical.digest(manifest)

    metadata = %{
      "schema_version" => "wotex-built-in-documentation/v2",
      "site_schema" => "doc-shell-site/v1",
      "profile" => manifest["profile"],
      "generation_id" => "publication-test",
      "cohort_digest" => digest("cohort"),
      "artifact" => ".wotex/site.etf",
      "artifact_digest" => digest("hosted site"),
      "catalogue_digest" => digest("{}"),
      "static_manifest_digest" => static_digest,
      "design_system" => design
    }

    write_file(root, ".wotex/hosted-site.json", JSON.encode!(metadata))
    write_file(root, "site-manifest.json", JSON.encode!(manifest))
  end

  defp fixture_storybook(root, base_path) do
    files = [
      {"assets/app.js", "component asset"},
      {"iframe.html", "frame"},
      {"index.html", "storybook"},
      {"index.json", JSON.encode!(%{"entries" => %{"story" => %{}}})}
    ]

    input =
      for {path, content} <- files do
        write_file(root, path, content)
        [path, <<0>>, content, <<0>>]
      end

    {:ok, design} = DesignContract.current()

    manifest = %{
      "schema_version" => "wotex-storybook-artifact/v1",
      "base_path" => base_path,
      "design_system" => design,
      "entrypoint" => "index.html",
      "index" => "index.json",
      "source_revision" => String.duplicate("a", 40),
      "file_count" => length(files),
      "story_count" => 1,
      "output_digest_algorithm" => "sha256-path-nul-content-v1",
      "output_digest" => digest(input)
    }

    write_file(root, "storybook-manifest.json", JSON.encode!(manifest))
    manifest
  end

  defp digest(bytes),
    do: "sha256:" <> Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)

  defp write_file(root, relative, bytes) do
    path = Path.join(root, relative)
    File.mkdir_p!(Path.dirname(path))
    File.write!(path, bytes)
  end

  defp temporary_path(name) do
    Path.join(System.tmp_dir!(), "wotex-#{name}-#{token()}")
  end

  defp token, do: Base.url_encode64(:crypto.strong_rand_bytes(12), padding: false)
end
