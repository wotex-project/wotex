defmodule Wotex.Modbus.Check.RegisterApproval do
  @moduledoc false

  alias Wotex.Modbus.Check.RegisterDeployment

  @workload "dbcd2b92c2bb5b3aca296e81823b337261cb4ac8735b68e1f38a0069adf06802"
  @digest ~r/\A[0-9a-f]{64}\z/

  @spec read!(String.t(), map()) :: map()
  def read!(sha, candidates) do
    true = Regex.match?(@digest, sha)
    bytes = File.read!("approval.json")
    ^sha = digest(bytes)
    @workload = digest(File.read!("workload.json"))

    %{
      "schema" => "wotex.register-check-approval@1",
      "scope" => "isolated-register-check",
      "assembly_sha256" => pin,
      "archive_sha256" => ^candidates,
      "workload_sha256" => @workload,
      "descriptor_sha256" => %{"cpp" => cpp, "rust" => rust} = descriptors,
      "valid_until_ms" => expiry,
      "disposition" => "isolated-software-check-only",
      "release" => "blocked",
      "exceptions" => [],
      "advisories" => advisories
    } = decision = JSON.decode!(bytes)

    true = map_size(decision) == 11 and map_size(descriptors) == 2
    true = cpp != rust and Enum.all?([cpp, rust], &Regex.match?(@digest, &1))
    true = is_integer(expiry) and expiry > System.system_time(:millisecond)
    {:ok, deployment} = RegisterDeployment.verify(pin)
    :ok = inventory!(deployment, advisories)

    %{
      deployment: deployment,
      approved: sha,
      descriptors: descriptors,
      expiry: expiry,
      verified_at: System.system_time(:millisecond)
    }
  rescue
    _ -> reraise "missing or invalid isolated register approval", __STACKTRACE__
  end

  defp inventory!(deployment, advisories) do
    file = File.read!("/opt/register/payload/components.json")
    true = deployment.members["components.json"] == digest(file)
    components = JSON.decode!(file)

    expected =
      for {_, %{"name" => name, "version" => version}} <- components["crates"],
          do: {"crates.io", name, version}

    system =
      for {name, version} <- components["toolchain"]["ubuntu_24_04"],
          do: {"Ubuntu:24.04:LTS", name, version}

    header = {nil, "nlohmann/json", components["nlohmann-json"]["version"]}
    entries = Enum.map(advisories, &source!/1)
    true = Enum.sort(entries) == Enum.sort([header | system ++ expected])
    :ok
  end

  # Bind the actual responses, including unresolved source-package matches.
  # The operator's independent pin permits only this isolated test. Neither
  # an empty result nor an approval here can lift a release block.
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
    true = map_size(package) == if(name == "nlohmann/json", do: 1, else: 2)
    {package["ecosystem"], name, version}
  end

  defp digest(data), do: :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)
end
