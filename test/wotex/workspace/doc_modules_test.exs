defmodule Wotex.Workspace.DocModulesTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Workspace.DocModules
  alias WotexWorkspace.Fixtures

  setup context do
    root = Fixtures.tmp_dir(context)

    Fixtures.write!(root, "packages/one/lib/form.ex", """
    defmodule Wotex.One.Form do
      @moduledoc "See `Wotex.One.Forms` and `t:Wotex.One.Form.t/0`."
    end
    """)

    %{root: root}
  end

  test "reports a module that no source defines, with its line", %{root: root} do
    Fixtures.write!(root, "packages/one/README.md", """
    # One

    Use `Wotex.One.Form.new/1`, then `Wotex.One.FORM`.
    """)

    assert Enum.map(DocModules.check(root), &DocModules.format/1) == [
             "packages/one/README.md:3: unknown module Wotex.One.FORM",
             "packages/one/lib/form.ex:2: unknown module Wotex.One.Forms"
           ]
  end

  test "accepts prefixes, options in backticks and other namespaces", %{root: root} do
    Fixtures.write!(root, "packages/one/lib/form.ex", "defmodule Wotex.One.Form do\nend\n")

    Fixtures.write!(root, "packages/one/usage-rules.md", """
    `Wotex.One`, `{Wotex.Gone, []}`, `%Wotex.One.Form{}`, `Plug.Conn`, `mix wotex.gone`,
    `Wotex.One.Form.new(a)` and Wotex.Gone without backticks.
    """)

    assert DocModules.check(root) == []
  end

  test "the documentation of this repository names only modules that exist" do
    assert Enum.map(DocModules.check(), &DocModules.format/1) == []
  end
end
