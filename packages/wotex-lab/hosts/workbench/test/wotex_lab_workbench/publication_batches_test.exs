defmodule WotexLabWorkbench.Test.PublicationBatchesTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias WotexLabWorkbench.Test.PublicationBatches

  @moduletag :tmp_dir

  test "a deterministic partition covers every distinct route once" do
    pages = for id <- 1..129, do: %{"route" => "/docs/page-#{id}/"}
    batches = PublicationBatches.split!(pages)
    assert Enum.map(batches, &length/1) == [64, 64, 1]
    assert List.flatten(batches) == Enum.sort_by(pages, & &1["route"])
    assert batches == PublicationBatches.split!(Enum.reverse(pages))

    for entries <- [[], [hd(pages) | pages], [%{"route" => nil}]] do
      assert_raise ArgumentError, fn -> PublicationBatches.split!(entries) end
    end
  end

  test "coverage needs both widths, the original inputs and every batch", %{tmp_dir: directory} do
    routes = for id <- 1..65, do: %{"route" => "/docs/#{id}/"}

    ctx = %{
      batches: PublicationBatches.split!(routes),
      cohort: "cohort",
      publication: "publication"
    }

    for {index, width} <- [{1, 320}, {1, 1280}, {2, 1280}] do
      :ok = PublicationBatches.record!(directory, ctx, index, width)
    end

    assert_raise ArgumentError, ~r/missing/, fn -> PublicationBatches.verify!(directory, ctx) end
    :ok = PublicationBatches.record!(directory, ctx, 2, 320)
    assert :ok = PublicationBatches.verify!(directory, ctx)

    assert_raise File.Error, fn -> PublicationBatches.record!(directory, ctx, 2, 320) end

    for changed <- [
          %{ctx | publication: "other"},
          %{ctx | cohort: "other"},
          %{ctx | batches: Enum.reverse(ctx.batches)}
        ] do
      assert_raise ArgumentError, ~r/mismatch/, fn ->
        PublicationBatches.verify!(directory, changed)
      end
    end

    extra = Path.join(directory, "copy.json")
    File.cp!(Path.join(directory, "2-320.json"), extra)
    assert_raise ArgumentError, ~r/extra/, fn -> PublicationBatches.verify!(directory, ctx) end
    File.rm!(extra)
    File.cp!(Path.join(directory, "1-1280.json"), Path.join(directory, "1-320.json"))
    assert_raise ArgumentError, ~r/mismatch/, fn -> PublicationBatches.verify!(directory, ctx) end
  end
end
