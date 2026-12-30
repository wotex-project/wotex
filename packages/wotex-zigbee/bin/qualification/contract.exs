defmodule Wotex.Zigbee.Check.Qualification.Contract do
  @moduledoc false

  import Bitwise

  @cases ~w(negotiate interview reset mains sleepy loss offline)
  @required ~w(coordinator_usb installed_firmware mains_interview sleepy_interview reporting_soak
               usb_recovery power_recovery isolated_backup_restore)
  @conditional ~w(cross_chip_restore channel_migration key_rotation)
  @target %{
    "remote_endpoint" => 3,
    "profile_id" => 260,
    "cluster" => 0,
    "attribute_id" => 0,
    "type" => 32,
    "manufacturer" => nil
  }
  @limits ~w(duration_ms max_gap_ms minimum_reports poll_ms batch timeout_ms role)
  @fields ~w(version installation_sha256 firmware_sha256 inventory_sha256 samples)
  @firmware String.duplicate("0", 63) <> "1"

  @spec plan(map(), map()) :: map()
  def plan(inventory, installation) do
    validate!(inventory)
    true = inventory["installation_sha256"] == digest(encode(installation))
    true = Regex.match?(~r/\A[0-9a-f]{40}\z/, installation["source_commit"])

    %{
      "version" => 1,
      "inventory" => inventory,
      "source_commit" => installation["source_commit"],
      "package" => "packages/wotex-zigbee",
      "runner_sha256" => installation["runner_sha256"],
      "peer_sha256" => installation["peer_sha256"],
      "cases" => @cases,
      "physical_cases" => physical()
    }
  end

  @spec physical() :: [map()]
  def physical do
    for id <- @required ++ @conditional do
      %{
        "id" => id,
        "requirement" => if(id in @required, do: "required", else: "conditional"),
        "status" => "not_run"
      }
    end
  end

  @spec validate!(map()) :: :ok
  def validate!(inventory) do
    true = Enum.sort(Map.keys(inventory)) == Enum.sort(@fields)
    %{"version" => version, "firmware_sha256" => @firmware, "samples" => [a, b]} = inventory
    true = version in [1, 2]
    true = pin?(inventory["inventory_sha256"]) and pin?(inventory["installation_sha256"])
    sample!(a, "mains", version)
    sample!(b, "sleepy", version)
  end

  defp sample!(sample, role, version), do: sample!(sample, role, version, 5_000, 32, 3_000)

  @spec device_sample!(map(), binary()) :: :ok
  def device_sample!(sample, role), do: sample!(sample, role, 2, 86_200_000, 1_024, 60_000)

  defp sample!(sample, role, version, duration, capacity, timeout) do
    true = target?(Map.drop(sample, @limits), version)
    true = sample["role"] == role and sample["duration_ms"] in 100..duration
    true = sample["minimum_reports"] in 1..1_000_000 and sample["batch"] in 1..capacity
    true = sample["max_gap_ms"] in 1..sample["duration_ms"]
    true = sample["poll_ms"] in 1..min(1_000, sample["duration_ms"])
    true = sample["timeout_ms"] in 1..timeout
    :ok
  end

  defp target?(selector, 1), do: selector === @target

  defp target?(selector, 2) do
    Enum.sort(Map.keys(selector)) == Enum.sort(Map.keys(@target)) and
      selector["remote_endpoint"] in 1..240 and
      Enum.all?(~w(profile_id cluster attribute_id), &(selector[&1] in 0..65_535)) and
      (is_nil(selector["manufacturer"]) or selector["manufacturer"] in 0..65_535) and
      match?({:ok, _}, Wotex.Zigbee.ZCL.Value.category(selector["type"]))
  end

  @spec worker_input(map(), binary()) :: binary()
  def worker_input(context, role) when role in ["mains", "sleepy"] do
    inventory = context.plan["inventory"]

    encode(%{
      "version" => inventory["version"],
      "inventory_sha256" => inventory["inventory_sha256"],
      "plan_sha256" => context.pin,
      "sample" => Enum.find(inventory["samples"], &(&1["role"] == role))
    })
  end

  def worker_input(_, _), do: encode(%{})

  @spec selector_digest(map()) :: binary()
  def selector_digest(sample) do
    code = sample["manufacturer"]
    tag = if is_nil(code), do: <<0>>, else: <<1, code::little-16>>

    digest(
      <<sample["remote_endpoint"], sample["profile_id"]::little-16, sample["cluster"]::little-16,
        sample["attribute_id"]::little-16, sample["type"], tag::binary>>
    )
  end

  @spec pin?(term()) :: boolean()
  def pin?(s), do: is_binary(s) and byte_size(s) == 64 and Regex.match?(~r/\A[0-9a-f]{64}\z/, s)

  @spec digest(iodata()) :: binary()
  def digest(bytes), do: Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)

  @spec encode(term()) :: binary()
  def encode(value), do: IO.iodata_to_binary([:json.encode(value, &json/2), "\n"])

  defp json(nil, _), do: "null"
  defp json(value, encoder), do: :json.encode_value(value, encoder)

  @spec decode(binary()) :: term()
  def decode(bytes) when byte_size(bytes) <= 65_536 do
    true = String.valid?(bytes)
    {value, :ok, rest} = :json.decode(bytes, :ok, %{null: nil, object_push: &unique/3})
    true = rest == ""
    nodes(value, 1, 0)
    value
  end

  defp unique(key, value, acc) do
    false = List.keymember?(acc, key, 0)
    [{key, value} | acc]
  end

  defp nodes(_, depth, count) when depth > 8 or count >= 1024, do: raise(ArgumentError)
  defp nodes(value, depth, count) when is_map(value), do: nodes(Map.values(value), depth, count)

  defp nodes(value, depth, count) when is_list(value) do
    Enum.reduce(value, count + 1, &nodes(&1, depth + 1, &2))
  end

  defp nodes(value, _, count) when not is_float(value), do: count + 1

  @spec private!(Path.t()) :: :ok
  def private!(path) do
    canonical!(path)
    %{type: :directory, mode: mode} = File.lstat!(path)
    true = band(mode, 0o077) == 0
    :ok
  end

  @spec canonical!(Path.t()) :: :ok
  def canonical!(path) do
    ^path = Path.expand(path)

    path
    |> Path.split()
    |> Enum.scan(&Path.join(&2, &1))
    |> Enum.each(fn part ->
      %{type: :directory} = File.lstat!(part)
    end)

    :ok
  end

  @spec read!(Path.t(), pos_integer()) :: binary()
  def read!(path, limit \\ 65_536) do
    ^path = Path.expand(path)
    canonical!(Path.dirname(path))
    %{type: :regular, size: size, links: 1} = before = File.lstat!(path)
    true = size <= limit
    bytes = File.read!(path)
    ^before = %{File.lstat!(path) | atime: before.atime}
    ^size = byte_size(bytes)
    bytes
  end

  @spec write!(Path.t(), binary()) :: :ok
  def write!(path, data) do
    ^path = Path.expand(path)
    private!(Path.dirname(path))
    File.write!(path, data, [:exclusive, :sync])
    File.chmod!(path, 0o600)
  end

  @spec create!(Path.t()) :: :ok
  def create!(path) do
    ^path = Path.expand(path)
    private!(Path.dirname(path))
    File.mkdir!(path)
    File.chmod!(path, 0o700)
  end
end
