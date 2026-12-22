defmodule WotexLabWorkbench.JsonValueTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias WotexLabWorkbench.JsonValue

  doctest JsonValue

  test "missing values and booleans stay what they are" do
    assert JsonValue.from([nil, true, false, :gauge]) == [nil, true, false, "gauge"]
    assert JsonValue.from(%{nil => nil, 1 => {:a, nil}}) == %{"nil" => nil, "1" => ["a", nil]}
    assert JsonValue.from(~U[2026-01-01 00:00:00Z]) == "2026-01-01T00:00:00Z"
  end

  test "a converted value can be written as JSON and read back unchanged" do
    value = %{points: [%{t: 1, value: 0.5}], freshness: nil, range: {1, 2}, stale: false}
    converted = JsonValue.from(value)
    assert Jason.decode!(Jason.encode!(converted)) == converted
    assert JsonValue.from(converted) == converted
  end
end
