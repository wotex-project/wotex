defmodule Wotex.Routines.InputValidationTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Error, InputValidation}

  test "a producer package that is not installed is named as missing" do
    assert {:error, %Error{code: :missing_producer}} =
             InputValidation.reader(:wotex_routines_absent_module, :read, [1])
  end

  test "an undefined function inside the producer is not reported as a missing package" do
    absent = :wotex_routines_absent_module
    broken = fn -> absent.read() end

    assert {:error, %Error{code: :invalid_input}} =
             InputValidation.reader(:erlang, :apply, [broken, []])
  end

  test "each size limit becomes one code and keeps a known path" do
    for code <- [
          :input_limit,
          :numeric_limit,
          :integer_overflow,
          :limit_or_json_error,
          :byte_limit_exceeded,
          :depth_limit_exceeded,
          :node_limit_exceeded,
          :string_limit_exceeded,
          :collection_limit_exceeded
        ] do
      assert {:error, %Error{code: :input_limit, path: "/sources/3/unit"}} =
               InputValidation.refusal({:error, %{code: code, path: "/sources/3/unit"}})
    end
  end

  test "producer codes keep their meaning" do
    for {code, expected} <- [
          unknown_required_contract: :unsupported_mapping,
          out_of_domain: :unsupported_representation,
          unsupported_semantics: :unsupported_representation,
          stale_basis: :stale_basis,
          inexact_conversion: :inexact_conversion,
          something_new: :invalid_input
        ] do
      assert {:error, %Error{code: ^expected}} =
               InputValidation.refusal({:error, %{code: code, path: ""}})
    end
  end

  test "a path never repeats text from the input" do
    for {path, expected} <- [
          {"/sources/secret/unit", "/sources"},
          {"/secret", ""},
          {"/sources/12345", "/sources"},
          {"/" <> String.duplicate("sources/", 100), ""},
          {nil, ""}
        ] do
      assert {:error, %Error{path: ^expected}} =
               InputValidation.refusal({:error, %{code: :invalid, path: path}})
    end

    assert {:error, %Error{code: :invalid_input, path: ""}} = InputValidation.refusal(:unexpected)
  end
end
