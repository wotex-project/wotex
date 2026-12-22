defmodule WotexLabWorkbenchWeb.AssetControllerTest do
  @moduledoc false

  use WotexLabWorkbenchWeb.ConnCase, async: false

  alias Wotex.Lab.DesignSystem

  setup do
    on_exit(fn -> Application.delete_env(:wotex_lab_workbench, :token_overrides) end)
  end

  test "valid overrides are added and wrong ones are left out", %{conn: conn} do
    plain = response(get(conn, "/css/tokens.css"), 200)
    assert plain == DesignSystem.stylesheet()

    Application.put_env(:wotex_lab_workbench, :token_overrides, %{
      "semantic.color.accent" => "#123456",
      "unknown-name" => "#000000",
      7 => "#000000",
      "semantic.color.canvas" => "red;} body{display:none"
    })

    changed = response(get(conn, "/css/tokens.css"), 200)
    assert String.starts_with?(changed, plain)
    added = String.replace_prefix(changed, plain, "")
    assert added =~ "semantic-color-accent:#123456;"
    refute added =~ "unknown-name"
    refute added =~ "canvas"
  end

  test "files that do not exist are 404, also outside the directory", %{conn: conn} do
    for path <- ~w(/docs-assets/missing.js /docs-search/missing.js /docs-search/..%2f..%2fmix.exs
                   /docs-assets/..%2fmix.exs) do
      assert response(get(conn, path), 404)
    end
  end
end
