defmodule Wotex.BLE.Check.Provisioned.Approval do
  @moduledoc false

  alias Wotex.BLE.Check.Provisioned.Deployment

  @workload "15825fba9137ed869fdc3098ace547597b933dc3b39a9b21022d7eea0b079d59"
  @sha ~r/\A[0-9a-f]{64}\z/
  @ubuntu "Ubuntu:24.04:LTS"

  @spec load!(String.t()) :: map()
  def load!(sha) do
    true = Regex.match?(@sha, sha)
    bytes = read!("/decision/approval.json")
    ^sha = Deployment.digest(bytes)
    workload = read!(Path.join(__DIR__, "workload.json"))
    @workload = Deployment.digest(workload)
    lock = Deployment.digest(read!("/consumer/mix.lock"))
    archives = decode!(read!("/consumer/archives.json"))
    ~w(wotex wotex_ble wotex_runtime) = Enum.sort(Map.keys(archives))
    true = Enum.all?(Map.values(archives), &Regex.match?(@sha, &1))

    %{
      "schema" => "wotex.bluez-check-approval@1",
      "scope" => "isolated-bluez-check",
      "assembly_sha256" => pin,
      "archive_sha256" => ^archives,
      "workload_sha256" => @workload,
      "lock_sha256" => ^lock,
      "descriptor_sha256" => descriptor,
      "valid_until_ms" => expiry,
      "disposition" => "isolated-software-check-only",
      "release" => "blocked",
      "exceptions" => [],
      "advisories" => advisories
    } = decision = decode!(bytes)

    12 = map_size(decision)
    true = Regex.match?(@sha, descriptor)
    {:ok, deployment} = Deployment.verify(pin)
    :ok = inventory!(deployment, advisories)
    now = System.system_time(:millisecond)
    true = is_integer(expiry) and expiry > now

    %{
      deployment: deployment,
      approved: sha,
      trust: :local_pin,
      descriptor: descriptor,
      archives: archives,
      lock: lock,
      workload: JSON.decode!(workload),
      workload_sha256: @workload,
      expiry: expiry,
      verified_at: now
    }
  rescue
    _ -> reraise "invalid or expired isolated BLE decision", __STACKTRACE__
  end

  defp decode!(bytes) do
    {record, nil, ""} =
      JSON.decode(bytes, nil,
        object_finish: fn fields, parent ->
          value = Map.new(fields)
          true = length(fields) == map_size(value)
          {value, parent}
        end
      )

    record
  end

  defp read!(file) do
    %{type: :regular, size: size} = File.lstat!(file)
    true = size in 1..1_048_576
    bytes = File.read!(file)
    ^size = byte_size(bytes)
    bytes
  end

  defp inventory!(deployment, advisories) do
    file = read!("/opt/ble/components.json")
    true = deployment.members["components.json"] == Deployment.digest(file)
    %{"system" => packages, "sources" => sources} = JSON.decode!(file)
    gcc = packages["libgcc-s1"]["version"]
    ^gcc = packages["libstdc++6"]["version"]

    required = [
      {nil, "nlohmann/json", sources["nlohmann-json"]["revision"]},
      {nil, "dbus", sources["libdbus"]["revision"]},
      {@ubuntu, "glibc", packages["libc6"]["version"]},
      {@ubuntu, "expat", packages["libexpat1"]["version"]},
      {@ubuntu, "gcc-14", gcc}
    ]

    entries = Enum.map(advisories, &source!/1)
    true = length(entries) == length(Enum.uniq(entries))
    [] = required -- entries
    :ok
  end

  # Keep the actual query and response, including unresolved distribution
  # matches. The independent approval is scoped to the isolated comparison.
  defp source!(
         %{
           "database" => "https://api.osv.dev/v1/querybatch",
           "observed_ms" => at,
           "query" => query,
           "result" => result
         } = source
       ) do
    true = map_size(source) == 4 and map_size(query) == 2
    true = is_integer(at) and at > 0 and at <= System.system_time(:millisecond)
    true = Map.keys(result) in [[], ["vulns"]]
    matches = Map.get(result, "vulns", [])
    true = is_list(matches)

    for match <- matches do
      %{"id" => id, "modified" => modified} = match
      true = is_binary(id) and byte_size(id) in 1..128
      {:ok, _, _} = DateTime.from_iso8601(modified)
    end

    %{"package" => %{"name" => name} = package, "version" => version} = query
    true = map_size(package) == if(name in ["dbus", "nlohmann/json"], do: 1, else: 2)
    {package["ecosystem"], name, version}
  end
end
