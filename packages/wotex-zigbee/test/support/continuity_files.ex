defmodule Wotex.Zigbee.TestContinuityFiles do
  @moduledoc false

  # Private test storage only. The supervisor owns an independent sealing
  # key for the life of the exercise. Neither it nor a device key is an input
  # to the installed library.
  alias Wotex.Zigbee.Continuity.Backup

  @limit 65_536
  @max_generation 32

  @spec create!(Path.t(), struct()) :: map()
  def create!(root, source) do
    File.chmod!(root, 0o700)
    File.mkdir!(Path.join(root, "records"))
    File.mkdir!(Path.join(root, "objects"))
    vault = %{root: root, key: :crypto.strong_rand_bytes(32)}

    peers =
      for id <- 1..2, into: %{} do
        peer = %{link: opaque(), network_in: 20 + id, link_in: 30 + id, link_out: 40 + id}
        {<<id::64>>, peer}
      end

    resident = %{network: opaque(), network_out: 90, peers: peers}
    initial = stage!(vault, 0, source, :initial, resident, nil)
    publish!(vault, initial)
    vault
  end

  @spec opaque() :: binary()
  def opaque, do: :crypto.strong_rand_bytes(16)

  @spec current!(map()) :: map()
  def current!(vault) do
    names = File.ls!(Path.join(vault.root, "records"))
    generation = length(names) - 1
    true = generation in 0..@max_generation
    true = Enum.sort(names) == Enum.sort(Enum.map(0..generation, &Integer.to_string/1))
    path = record(vault, generation)
    %File.Stat{type: :directory} = File.lstat!(Path.dirname(path))
    read!(vault, path, :record, generation)
  end

  @spec image!(map(), Backup.t()) :: map()
  def image!(vault, locator) do
    digest = locator.sealed_sha256
    file = object(vault, digest)
    bytes = bounded!(file)
    ^digest = :crypto.hash(:sha256, bytes)
    {source, image} = open!(vault, bytes, :image, locator.generation)
    true = source === locator.source
    image
  end

  @spec snapshot!(map(), struct(), pos_integer(), map()) :: Backup.t()
  def snapshot!(vault, profile, generation, resident) do
    digest = store!(vault, :image, generation, {profile, resident})
    {:ok, backup} = Backup.new(profile, generation, digest)
    backup
  end

  @spec stage!(map(), non_neg_integer(), struct(), atom(), map(), Backup.t() | nil) :: map()
  def stage!(vault, generation, profile, status, resident, backup)
      when generation in 0..@max_generation do
    digest = store!(vault, :resident, generation, {profile, resident})
    row = %{profile: profile, status: status, backup: backup, watermark: resident, object: digest}
    bytes = seal(vault, :record, generation, row)
    path = write!(vault, bytes)
    %{path: path, expected: Map.merge(row, %{resident: resident, generation: generation})}
  end

  @spec verify!(map(), map()) :: :ok
  def verify!(vault, %{path: path, expected: expected}) do
    ^expected = read!(vault, path, :record, expected.generation)
    :ok
  end

  # Reserve the next generation independently of its contents. A missing
  # record then fences the store instead of making a consumed image current
  # again. A single no-replace link publishes the complete record.
  @spec publish!(map(), map(), (-> :ok)) :: :ok
  def publish!(vault, stage, recheck \\ fn -> :ok end) do
    path = record(vault, stage.expected.generation)
    File.mkdir!(Path.dirname(path))
    :ok = recheck.()
    File.ln!(stage.path, path)
  end

  @spec record(map(), non_neg_integer()) :: Path.t()
  def record(vault, generation),
    do: Path.join([vault.root, "records", Integer.to_string(generation), "record"])

  @spec object(map(), binary()) :: Path.t()
  def object(vault, digest), do: Path.join([vault.root, "objects", Base.encode16(digest)])

  defp read!(vault, path, role, generation) do
    row = open!(vault, bounded!(path), role, generation)
    digest = row.object
    bytes = bounded!(object(vault, digest))
    ^digest = :crypto.hash(:sha256, bytes)
    {profile, resident} = open!(vault, bytes, :resident, generation)
    true = profile === row.profile
    Map.merge(row, %{resident: resident, generation: generation})
  end

  defp store!(vault, role, generation, value) do
    bytes = seal(vault, role, generation, value)
    write!(vault, bytes)
    :crypto.hash(:sha256, bytes)
  end

  defp write!(vault, bytes) do
    path = object(vault, :crypto.hash(:sha256, bytes))

    File.open!(path, [:write, :exclusive, :raw, :binary], fn file ->
      File.chmod!(path, 0o600)
      :ok = :file.write(file, bytes)
      :ok = :file.sync(file)
    end)

    path
  end

  defp bounded!(path) do
    %File.Stat{type: :regular, size: size} = File.lstat!(path)
    true = size in 29..@limit

    File.open!(path, [:read, :raw, :binary], fn file ->
      {:ok, bytes} = :file.read(file, @limit + 1)
      ^size = byte_size(bytes)
      bytes
    end)
  end

  defp seal(vault, role, generation, value) do
    nonce = :crypto.strong_rand_bytes(12)
    bytes = :erlang.term_to_binary(value)
    true = byte_size(bytes) <= @limit - 28

    {ciphertext, tag} =
      :crypto.crypto_one_time_aead(
        :aes_256_gcm,
        vault.key,
        nonce,
        bytes,
        domain(role, generation),
        16,
        true
      )

    nonce <> tag <> ciphertext
  end

  # Only authenticated, locally generated terms ever reach the decoder.
  defp open!(vault, <<nonce::binary-12, tag::binary-16, body::binary>>, role, generation) do
    bytes =
      :crypto.crypto_one_time_aead(
        :aes_256_gcm,
        vault.key,
        nonce,
        body,
        domain(role, generation),
        tag,
        false
      )

    true = is_binary(bytes)
    {value, used} = :erlang.binary_to_term(bytes, [:safe, :used])
    ^used = byte_size(bytes)
    value
  end

  defp domain(role, generation), do: "offline-fixture-v1/#{role}/#{generation}"
end
