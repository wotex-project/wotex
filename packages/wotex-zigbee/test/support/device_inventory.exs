Code.require_file("../../bin/qualification/contract.exs", __DIR__)

for source <- ~w(plan samples record review cli) do
  Code.require_file("../../bin/device/#{source}.exs", __DIR__)
end

defmodule Wotex.Zigbee.TestDeviceInventory do
  @moduledoc false

  alias Wotex.Zigbee.Check.Qualification.Contract, as: C

  @spec private(Path.t()) :: map()
  def private(root) do
    File.chmod!(root, 0o700)
    directory = Path.join(root, "records")
    C.create!(directory)

    %{
      input: Path.join(root, "input.json"),
      plan: Path.join(root, "plan.json"),
      index: Path.join(root, "index.json"),
      directory: directory
    }
  end

  @spec inventory() :: map()
  def inventory do
    data = C.decode(C.read!(Path.join(__DIR__, "qualification/inventory-v2.json")))

    keys =
      ~w(host installation adapter coordinator firmware protocol network policy isolation mains sleepy)

    cohort = Map.new(keys, &{&1, C.digest("synthetic: " <> &1)})
    grants = Map.new(C.physical(), &{&1["id"], C.digest("grant: " <> &1["id"])})

    %{
      "version" => 1,
      "run_sha256" => C.digest("fixture run"),
      "inventory_sha256" => data["inventory_sha256"],
      "cohort" => Map.put(cohort, "firmware", data["firmware_sha256"]),
      "bindings" => %{"mains" => C.digest("primary"), "sleepy" => C.digest("secondary")},
      "grants" => grants,
      "samples" => data["samples"]
    }
  end
end
