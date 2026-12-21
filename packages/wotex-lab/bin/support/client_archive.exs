Code.require_file("child_environment.exs", __DIR__)
Code.require_file("work_directory.exs", __DIR__)

defmodule Wotex.Lab.Check.ClientArchive do
  @moduledoc false

  alias Wotex.Lab.Check.{ChildEnvironment, WorkDirectory}

  @members ~w(LICENSE README.md dist/index.d.ts dist/index.js package.json)
  @max_bytes 131_072

  @spec check!(Path.t(), Path.t(), map()) :: :ok
  def check!(archive, client, generated), do: check!(archive, client, generated, fn _ -> :ok end)

  @spec check!(Path.t(), Path.t(), map(), (Path.t() -> :ok)) :: :ok
  def check!(archive, client, generated, exercise) do
    %{type: :regular, size: size} = File.lstat!(archive)
    true = size in 1..@max_bytes
    bytes = File.read!(archive)
    :ok = validate(bytes, generated)
    work = WorkDirectory.create!(System.tmp_dir!(), :package)

    try do
      # Install the checked bytes in a fresh project outside the package tree.
      File.write!(Path.join(work, "client.tgz"), bytes, [:exclusive])
      File.write!(Path.join(work, "package.json"), ~S({"private":true,"type":"module"}))
      File.cp!(Path.join(client, "test/client.test.mjs"), Path.join(work, "client.test.mjs"))

      run!(work, "npm", ~w(install --offline --ignore-scripts --no-audit --no-fund --no-save
                         --package-lock=false ./client.tgz))
      :ok = installed(work, generated)
      run!(work, "node", ~w(--test client.test.mjs))
      :ok = exercise.(work)
      :ok = installed(work, generated)
      ^bytes = File.read!(archive)

      digest = :crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)

      IO.puts("The installed npm client passed its API tests with archive SHA-256 #{digest}")
    after
      File.rm_rf!(work)
    end
  end

  @spec validate(binary(), map()) :: :ok | {:error, :invalid_client_archive}
  def validate(bytes, generated)
      when is_binary(bytes) and byte_size(bytes) in 1..@max_bytes and is_map(generated) do
    expected = for name <- @members, do: {~c"package/#{name}", Map.fetch!(generated, name)}
    source = {:binary, unpack!(bytes)}
    {:ok, headers} = :erl_tar.table(source, [:verbose])
    actual = Enum.map(headers, &header!/1)

    true =
      Enum.sort(actual) ==
        Enum.sort(Enum.map(expected, fn {name, data} -> {name, byte_size(data)} end))

    {:ok, files} = :erl_tar.extract(source, [:memory])
    true = Enum.sort(files) == Enum.sort(expected)
    :ok
  rescue
    _ -> {:error, :invalid_client_archive}
  end

  def validate(_, _), do: {:error, :invalid_client_archive}

  @spec installed(Path.t(), map()) :: :ok | {:error, :invalid_installed_client}
  def installed(work, generated) do
    modules = Path.join(work, "node_modules")
    scope = Path.join(modules, "@wotex")
    root = Path.join(scope, "lab-client")
    expected = Enum.map(@members, &{&1, Map.fetch!(generated, &1)})

    case entries!(modules) do
      ["@wotex"] ->
        :ok

      [".package-lock.json", "@wotex"] ->
        %{type: :regular} = File.lstat!(Path.join(modules, ".package-lock.json"))
    end

    ["lab-client"] = entries!(scope)
    ~w(LICENSE README.md dist package.json) = entries!(root)
    ~w(index.d.ts index.js) = entries!(Path.join(root, "dist"))

    for {name, data} <- expected do
      path = Path.join(root, name)
      %{type: :regular, size: size} = File.lstat!(path)
      true = size == byte_size(data)
      ^data = File.read!(path)
    end

    :ok
  rescue
    _ -> {:error, :invalid_installed_client}
  end

  defp entries!(path) do
    %{type: :directory} = File.lstat!(path)
    Enum.sort(File.ls!(path))
  end

  defp header!({name, :regular, size, _, mode, _, _}) when Bitwise.band(mode, 0o7111) == 0,
    do: {name, size}

  defp unpack!(bytes) do
    stream = :zlib.open()

    try do
      :ok = :zlib.inflateInit(stream, 31)
      data = inflate!(stream, bytes, @max_bytes, [])
      :ok = :zlib.inflateEnd(stream)
      data
    after
      :zlib.close(stream)
    end
  end

  defp inflate!(stream, input, remaining, acc) do
    {state, chunk} = :zlib.safeInflate(stream, input)
    left = remaining - IO.iodata_length(chunk)
    true = left >= 0

    case state do
      :finished -> IO.iodata_to_binary(Enum.reverse([chunk | acc]))
      :continue -> inflate!(stream, [], left, [chunk | acc])
    end
  end

  defp run!(work, name, args) do
    executable = System.find_executable(name) || raise "#{name} is required"
    env = Map.new(ChildEnvironment.cleared())

    overrides = %{
      "HOME" => work,
      "PATH" => System.fetch_env!("PATH"),
      "TMPDIR" => work,
      "npm_config_cache" => Path.join(work, "cache"),
      "npm_config_userconfig" => Path.join(work, ".npmrc"),
      "npm_config_update_notifier" => "false",
      "npm_config_offline" => "true"
    }

    case System.cmd(executable, args,
           cd: work,
           env: Map.merge(env, overrides),
           stderr_to_stdout: true
         ) do
      {_, 0} -> :ok
      {_, status} -> raise "installed client #{name} check failed (#{status})"
    end
  end
end
