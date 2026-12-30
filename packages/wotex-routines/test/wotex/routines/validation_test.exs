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
      digest = digest(bytes)

      assert Validation.bounded(data, limits) == :ok
      assert Validation.bounded_hash(data, limits) == {:ok, digest}
      assert Validation.hash(data, limits) == {:ok, digest}
    end
  end

  test "the exact byte limit includes escapes, keys, delimiters and signs", %{limits: limits} do
    max = 9_223_372_036_854_775_807

    for data <- [
          %{"\0" => ["é\\\n\"", nil, false, true]},
          %{"\t" => %{"a" => [], "b" => %{}, "c" => ""}},
          [max, -max, 0],
          [0.0, -0.5, 1.0e120],
          String.duplicate(<<1>>, 16)
        ] do
      {:ok, bytes} = Wotex.JSON.encode(data)
      exact = %{limits.data | "max_bytes" => byte_size(bytes), "max_integer" => max}
      {:ok, fits} = Limits.new(exact)
      {:ok, short} = Limits.new(%{exact | "max_bytes" => byte_size(bytes) - 1})

      assert Validation.bounded(data, fits) == :ok
      assert Validation.bounded_hash(data, fits) == {:ok, digest(bytes)}
      assert {:error, %Error{code: :limit_or_json_error} = error} = Validation.bounded(data, short)
      assert Validation.bounded_hash(data, short) == {:error, error}
    end
  end

  test "a float still checks later integers before falling back to exact encoding", %{
    limits: limits
  } do
    {:ok, tiny} = Limits.new(%{limits.data | "max_bytes" => 2})

    for data <- [[1.0, 1001, nil], [1001, 1.0], %{"a" => 1.0, "b" => [-1001]}] do
      assert {:error, %Error{code: :integer_overflow} = error} = Validation.bounded(data, tiny)
      assert Validation.bounded_hash(data, tiny) == {:error, error}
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

  defp digest(bytes), do: "sha256:" <> Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
end
