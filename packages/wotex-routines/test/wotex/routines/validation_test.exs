defmodule Wotex.Routines.ValidationTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Error, Limits, Validation}

  setup do
    {:ok, limits} =
      Limits.new(%{
        "max_bytes" => 64,
        "max_depth" => 4,
        "max_nodes" => 8,
        "max_string_bytes" => 16,
        "max_collection_size" => 4,
        "max_integer" => 1000
      })

    %{limits: limits}
  end

  test "a bounded digest is the digest of the canonical bytes", %{limits: limits} do
    for data <- [nil, 1000, -1000, "é\n", [], %{}, %{"b" => [1, true], "a" => %{"c" => 1.5}}] do
      {:ok, bytes} = Wotex.JSON.encode(data)
      digest = "sha256:" <> Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)

      assert Validation.bounded(data, limits) == :ok
      assert Validation.bounded_hash(data, limits) == {:ok, digest}
      assert Validation.hash(data, limits) == {:ok, digest}
    end
  end

  test "a bounded digest refuses everything the bound refuses", %{limits: limits} do
    # The last value fits the string limits, but its encoded form does not fit max_bytes.
    long = List.duplicate("\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n\n", 3)

    for {data, code} <- [
          {%{"a" => [1001]}, :integer_overflow},
          {%{"a" => -1001}, :integer_overflow},
          {[1001, self()], :limit_or_json_error},
          {[1, 2, 3, 4, 5], :limit_or_json_error},
          {[[[[[]]]]], :limit_or_json_error},
          {"12345678901234567", :limit_or_json_error},
          {%{1 => 2}, :limit_or_json_error},
          {[1 | 2], :limit_or_json_error},
          {long, :limit_or_json_error}
        ] do
      assert {:error, %Error{code: ^code} = error} = Validation.bounded(data, limits)
      assert Validation.bounded_hash(data, limits) == {:error, error}
    end
  end
end
