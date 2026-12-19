defmodule Wotex.Routines.SchemaTest do
  @moduledoc false

  use ExUnit.Case, async: true

  setup_all do
    priv =
      :wotex_routines
      |> :code.priv_dir()
      |> List.to_string()

    schema =
      priv
      |> Path.join("schemas/wro-01.schema.json")
      |> File.read!()
      |> JSON.decode!()

    corpus =
      priv
      |> Path.join("vectors/wro-01.json")
      |> File.read!()
      |> JSON.decode!()

    %{schema: ExJsonSchema.Schema.resolve(schema), corpus: corpus, priv: priv}
  end

  test "every embedded Fact schema enforces exact source and receipt precision", context do
    schemas =
      for path <- Path.wildcard(Path.join(context.priv, "schemas/*.json")),
          raw = JSON.decode!(File.read!(path)),
          get_in(raw, ["definitions", "fact"]) do
        ExJsonSchema.Schema.resolve(%{
          "definitions" => raw["definitions"],
          "$ref" => "#/definitions/fact"
        })
      end

    assert length(schemas) == 10

    for schema <- schemas, key <- ["source_time", "received_at"] do
      exact = Map.put(context.corpus["fact"], key, "2026-10-12T03:04:05.123456000Z")
      assert :ok == ExJsonSchema.Validator.validate(schema, exact)

      for suffix <- ["0000001Z", "123456789+04:00", "12345600001Z"] do
        lossy = Map.put(exact, key, "2026-10-12T03:04:05." <> suffix)
        assert {:error, _} = ExJsonSchema.Validator.validate(schema, lossy)
      end
    end
  end

  test "the offline schema accepts the independently authored contract corpus", context do
    values =
      context.corpus["bases"] ++
        [context.corpus["fact"], context.corpus["limits"], context.corpus["registry"]]

    for value <- values do
      assert :ok == ExJsonSchema.Validator.validate(context.schema, value)
    end
  end

  test "each mandatory basis member is required and unknown semantics are refused", context do
    basis = hd(context.corpus["bases"])

    for key <- Map.keys(basis) do
      assert {:error, _} = ExJsonSchema.Validator.validate(context.schema, Map.delete(basis, key))
    end

    for data <- [
          Map.put(basis, "script", "run"),
          put_in(basis, ["affordance", "operation"], "toggle"),
          put_in(basis, ["value", "unit", "dimension"], "battery_fraction_from_voltage"),
          put_in(basis, ["analysis", "profile"], %{"id" => "undeclared"}),
          put_in(basis, ["timing", "uncertainty"], "assume_success")
        ] do
      assert {:error, _} = ExJsonSchema.Validator.validate(context.schema, data)
    end
  end
end
