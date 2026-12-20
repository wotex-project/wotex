defmodule WotexLabWorkbench.FormalTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Lab.Error
  alias Wotex.Lab.Evidence.Digest
  alias WotexLabWorkbench.Formal

  test "the optional profile exposes a closed catalogue" do
    assert map_size(Formal.properties()) > 0
    assert :safe in Formal.variants()

    {property, _} = Enum.at(Formal.properties(), 0)

    assert {:ok, ^property, :safe} =
             Formal.admit(Atom.to_string(property), "safe")

    assert {:error, %Error{code: :unknown_selection}} = Formal.admit("caller", "safe")
    assert {:error, %Error{code: :unknown_selection}} = Formal.admit(property, :safe)

    assert {:error, %Error{code: :unknown_selection}} =
             Formal.verify(:caller_property, :caller_variant)
  end

  @tag :reference_formal
  test "only an explicitly configured engine verifies the model" do
    engine = System.get_env("WOTEX_LAB_MAUDE")
    assert Application.fetch_env!(:wotex_lab_workbench, :formal_engine) == engine

    if expected = System.get_env("WOTEX_LAB_REFERENCE_MAUDE_DIGEST") do
      assert engine && Digest.file!(engine) == expected
    end

    if engine do
      digest = Digest.file!(engine)

      assert {:ok, %{binary_digest: ^digest, engine: %{maude: "3.5.1"}} = profile} =
               Formal.profile()

      assert {:ok, result} = Formal.verify(:no_simultaneous_heat_cool, :safe)
      assert result.status == :verified_in_model
      assert result.exhaustion.basis == :complete_search
      assert result.exhaustion.states > 100
      assert result.engine == profile.engine
      assert result.model.digest == profile.model.digest
      assert is_nil(result.counterexample)
    else
      assert {:error, :unsupported} = Formal.profile()
      assert {:error, :unsupported} = Formal.verify(:no_simultaneous_heat_cool, :safe)
    end
  end
end
