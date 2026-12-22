defmodule Wotex.DocumentationTest do
  @moduledoc false

  use ExUnit.Case, async: true

  doctest Wotex.DataSchema
  doctest Wotex.Form
  doctest Wotex.JSON
  doctest Wotex.PropertyAffordance
  doctest Wotex.SecurityScheme
end
