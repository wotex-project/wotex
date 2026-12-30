defmodule Wotex.Thread.JoinerNetwork do
  @moduledoc false

  alias Wotex.Thread.SoftwareNetwork

  @spec prepare(Path.t()) :: map()
  def prepare(root) do
    rcp = System.fetch_env!("WOTEX_THREAD_RCP")
    observer = System.fetch_env!("WOTEX_THREAD_OBSERVER")
    digest = System.fetch_env!("WOTEX_THREAD_OBSERVER_SHA256")
    :ok = verify(observer, digest)
    :ok = verify(rcp, System.fetch_env!("WOTEX_THREAD_RCP_SHA256"))

    pair =
      for role <- [:leader, :joiner], into: %{} do
        options = SoftwareNetwork.host_options(role, root, allow_network_creation: role == :leader)
        {role, options}
      end

    :ok = validate(pair, root, rcp)
    %{root: root, pair: pair, source: observer, digest: digest}
  end

  @spec validate(map(), Path.t(), Path.t()) :: :ok | {:error, :invalid_pair}
  def validate(pair, root, rcp) do
    valid =
      Path.type(rcp) == :absolute and Path.basename(rcp) == "ot-rcp" and
        not String.contains?(rcp, ["?", "#", "%", "\0"]) and
        Enum.all?([leader: 41, joiner: 42], fn {role, node} ->
          config = Map.fetch!(pair, role)

          config[:radio_url] == "spinel+hdlc+forkpty://#{rcp}?forkpty-arg=#{node}" and
            config[:interface] == "wth#{role}" and config[:storage_mode] == :create_new and
            config[:storage_path] == Path.join([root, "stores", Atom.to_string(role)]) and
            config[:allow_network_creation] == (role == :leader)
        end)

    if valid, do: :ok, else: {:error, :invalid_pair}
  end

  @spec verify(Path.t(), term()) :: :ok | {:error, :unverified_executable}
  def verify(file, expected) do
    with {:ok, %{type: :regular}} <- File.lstat(file),
         {:ok, bytes} <- File.read(file),
         ^expected <- Base.encode16(:crypto.hash(:sha256, bytes), case: :lower) do
      :ok
    else
      _ -> {:error, :unverified_executable}
    end
  end

  @spec options(map(), atom(), atom(), pid()) :: keyword()
  def options(network, role, mode, owner) do
    path = Path.join(network.root, "#{role}-#{mode}")
    File.cp!(network.source, path)
    File.chmod!(path, 0o700)
    :ok = verify(path, network.digest)

    Keyword.merge(Map.fetch!(network.pair, role),
      executable: path,
      executable_sha256: network.digest,
      storage_mode: mode,
      owner: owner
    )
  end

  @spec sample(Path.t()) :: map()
  def sample(path) do
    with {:ok, data} when byte_size(data) <= 512 <- File.read(path <> ".json"),
         {:ok,
          %{"starts" => n, "active" => active, "admissions" => count, "peers" => peers} = record}
         when map_size(record) == 4 and n in 0..2 and is_boolean(active) and count in 0..1 and
                is_list(peers) <-
           Jason.decode(data),
         true <- length(peers) <= 16 and Enum.all?(peers, &(&1 in 0..65_535)) do
      record
    else
      {:error, :enoent} -> %{}
      _ -> raise "invalid SDK simulation observation"
    end
  end
end
