defmodule Wotex.Nx.BatchLayoutTest do
  @moduledoc false

  @behaviour Wotex.Nx.UnitConverter

  use ExUnit.Case, async: true

  alias Wotex.Nx.{Encoded, Encoder, Error, Row, Schema, TestFactory, Window}

  @impl Wotex.Nx.UnitConverter
  def convert(value, "input", "Cel", _, owner) do
    send(owner, {:conversion, value})
    if value == -1, do: {:error, :refused}, else: {:ok, value / 2}
  end

  test "a mixed batch matches independently stacked rows at every split" do
    integer = %{"type" => "integer"}
    data = %{"type" => "array", "items" => integer, "minItems" => 2, "maxItems" => 2}

    vector =
      TestFactory.feature(
        name: "z",
        data_schema: TestFactory.data_schema(data),
        dtype: :s16,
        missing: {:fill, -3}
      )

    scalar = TestFactory.feature(name: "a", dtype: :f32, normalization: {:z_score, 10, 2})
    schema = TestFactory.schema([vector, scalar], batch_key: {:measurement, 7})

    rows = [
      TestFactory.row(91, %{"a" => reading(44), "z" => samples([-32_768, 32_767])}),
      TestFactory.row(32, %{"z" => samples([1, 2], :bad), "a" => reading(28, :uncertain)}),
      TestFactory.row(63, %{"a" => reading(15)}),
      TestFactory.row(70, %{"a" => reading(4), "z" => nil}),
      TestFactory.row(75, %{"z" => samples([0, -8], :uncertain), "a" => reading(0)})
    ]

    expected =
      [
        entry([-32_768, 32_767], 6.0, 1, [0, 0]),
        entry([-3, -3], 2.0, 0, [2, 1]),
        entry([-3, -3], -1.25, 0, [3, 0]),
        entry([-3, -3], -4.0, 0, [3, 0]),
        entry([0, -8], -5.0, 1, [1, 0])
      ]
      |> Nx.Batch.stack()
      |> Nx.Batch.key({:measurement, 7})

    assert {:ok, encoded} = Encoder.encode(rows, schema, unit_converter: {__MODULE__, self()})
    assert Encoded.feature_order(encoded) == ["z", "a"]
    assert Encoded.timestamps(encoded) == [91, 32, 63, 70, 75]
    assert Encoded.provenance(encoded) == Enum.map(rows, & &1.provenance)

    for expected <- [44, 28, 15, 4, 0] do
      assert_received {:conversion, actual}
      assert actual == expected
    end

    refute_received {:conversion, _}

    batch = Encoded.batch(encoded)
    assert_same_batch(batch, expected)

    for cut <- 1..4 do
      {left, right} = Nx.Batch.split(batch, cut)
      {expected_left, expected_right} = Nx.Batch.split(expected, cut)
      assert_same_batch(left, expected_left)
      assert_same_batch(right, expected_right)
      assert_same_batch(Nx.Batch.merge(left, right), expected)
    end
  end

  test "wide nested arrays retain row boundaries and broadcast one mask per feature" do
    width = 8_193
    item = %{"type" => "integer"}
    inner = %{"type" => "array", "items" => item, "minItems" => width, "maxItems" => width}
    outer = %{"type" => "array", "items" => inner, "minItems" => 2, "maxItems" => 2}

    feature =
      TestFactory.feature(
        name: "levels",
        data_schema: TestFactory.data_schema(outer),
        dtype: :u4,
        missing: {:fill, 15}
      )

    schema = TestFactory.schema([feature], batch_key: :levels)
    inputs = [0, nil, 1, 2, nil, 3, 4]

    rows =
      for {level, index} <- Enum.with_index(inputs) do
        value = List.duplicate(List.duplicate(level, width), 2)
        TestFactory.row(index, %{"levels" => if(level, do: samples(value))})
      end

    reference =
      for level <- inputs do
        values = Nx.tensor(List.duplicate(List.duplicate(level || 15, width), 2), type: :u4)
        mask = Nx.broadcast(Nx.tensor(if(level, do: 1, else: 0), type: :u8), {2, width})
        codes = Nx.tensor([if(level, do: 0, else: 3)], type: :u8, names: [:feature])
        {{values}, {mask}, codes}
      end

    assert {:ok, encoded} = Encoder.encode(rows, schema)
    expected = Nx.Batch.key(Nx.Batch.stack(reference), :levels)

    assert_same_batch(encoded.batch, expected)

    for cut <- 1..6 do
      {left, right} = Nx.Batch.split(encoded.batch, cut)
      {before, after_cut} = Nx.Batch.split(expected, cut)
      assert_same_batch(left, before)
      assert_same_batch(right, after_cut)
      assert_same_batch(Nx.Batch.merge(left, right), expected)
    end
  end

  test "allowing non-finite readings does not defer a failed host conversion" do
    feature = TestFactory.feature(allow_non_finite?: true)
    schema = TestFactory.schema([feature])
    first = TestFactory.observation(value: Integer.pow(2, 1024))

    rows = [
      TestFactory.row(1, %{feature.name => first}),
      TestFactory.row(2, %{feature.name => reading(42)})
    ]

    assert {:error, %Error{code: :tensor_construction_failed}} =
             Encoder.encode(rows, schema, unit_converter: {__MODULE__, self()})

    refute_received {:conversion, _}
  end

  test "unit conversions follow row and schema order, skip rejected quality and stop on error" do
    fields = for name <- ~w(z a), do: TestFactory.feature(name: name, missing: {:fill, 2.0})
    schema = TestFactory.schema(fields)

    rows = [
      TestFactory.row(8, %{"a" => reading(2), "z" => reading(4)}),
      TestFactory.row(9, %{"a" => reading(6), "z" => reading(100, :bad)}),
      TestFactory.row(10, %{"a" => reading(8), "z" => reading(-1)}),
      TestFactory.row(11, %{"z" => reading(10)})
    ]

    assert {:error, %Error{phase: :unit, code: :unit_conversion_failed}} =
             Encoder.encode(rows, schema, unit_converter: {__MODULE__, self()})

    for expected <- [4, 2, 6, -1] do
      assert_received {:conversion, actual}
      assert actual == expected
    end

    refute_received {:conversion, _}
  end

  test "a bad row anywhere prevents every conversion" do
    row = TestFactory.row(8, %{"temperature" => reading(4)})
    schema = TestFactory.schema()

    for invalid <- [
          Map.delete(row, :observations),
          Map.delete(row, :timestamp),
          Map.delete(row, :provenance),
          Map.put(row, :extra, true),
          %{row | observations: %Date{year: 2020, month: 1, day: 1}},
          %{row | provenance: %{"temperature" => "alien"}},
          %{row | provenance: %{"other" => nil}},
          %{row | provenance: nil}
        ] do
      assert {:error, %Error{phase: :encoding, code: :invalid_rows}} =
               Encoder.encode([row, invalid], schema, unit_converter: {__MODULE__, self()})

      refute_received {:conversion, _}
    end
  end

  test "opaque structs cannot hide missing fields behind their tag" do
    row = TestFactory.row(8, %{})
    feature = TestFactory.feature()
    schema = TestFactory.schema([feature])
    {:ok, window} = Window.new(start: 0, step: 1, count: 1)

    for broken <- incomplete(schema) do
      assert {:error, %Error{code: :invalid_encoder_input}} = Encoder.encode([row], broken)
      assert {:error, %Error{code: :invalid_window_input}} = Window.resample([], broken, window)
    end

    for broken <- incomplete(window) do
      assert {:error, %Error{code: :invalid_window_input}} = Window.resample([], schema, broken)
    end

    for broken <- incomplete(feature) do
      assert {:error, %Error{code: :invalid_features}} = Schema.new(features: [broken])
    end

    for broken <- incomplete(reading(12)) do
      assert {:error, %Error{code: :invalid_row_observations}} =
               Row.new(8, %{"temperature" => broken})
    end
  end

  test "improper collections produce the owning boundary error" do
    feature = TestFactory.feature()
    schema = TestFactory.schema([feature])
    {:ok, window} = Window.new(start: 0, step: 1, count: 1)

    assert {:error, %Error{code: :invalid_features}} = Schema.new(features: [feature | nil])

    assert {:error, %Error{code: :invalid_window_input}} =
             Window.resample([reading(1) | nil], schema, window)

    assert {:error, %Error{code: :invalid_encoder_input}} =
             Encoder.encode([TestFactory.row(0, %{}) | nil], schema)
  end

  defp incomplete(value) do
    for field <- Map.keys(Map.from_struct(value)), extra <- [false, true] do
      dropped = Map.delete(value, field)
      if extra, do: Map.put(dropped, :substitution, nil), else: dropped
    end
  end

  defp reading(value, quality \\ :good),
    do: TestFactory.observation(unit: "input", value: value, quality: quality)

  defp samples(value, quality \\ :good),
    do: TestFactory.observation(unit: nil, value: value, quality: quality)

  defp entry(samples, scalar, observed, quality) do
    {{Nx.tensor(samples, type: :s16), Nx.tensor(scalar, type: :f32)},
     {Nx.tensor([observed, observed], type: :u8), Nx.tensor(1, type: :u8)},
     Nx.tensor(quality, type: :u8, names: [:feature])}
  end

  defp assert_same_batch(actual, expected) do
    assert actual.key == expected.key
    assert actual.size == expected.size
    assert actual.template == expected.template

    assert Nx.Defn.jit_apply(&Function.identity/1, [actual]) ==
             Nx.Defn.jit_apply(&Function.identity/1, [expected])
  end
end
