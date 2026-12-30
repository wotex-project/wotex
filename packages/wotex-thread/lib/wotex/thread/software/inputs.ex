defmodule Wotex.Thread.Software.Inputs do
  @moduledoc false

  alias Wotex.Thread.Native.Source

  @doc "Reads both required case inventories from the test checkout."
  @spec inventory(Path.t()) :: {:ok, map()} | {:error, :invalid_software_inventory}
  def inventory(root) do
    with {:ok, bytes} <-
           File.read(Path.join(root, "test/software/acceptance.json")),
         {:ok,
          %{
            "format" => "wotex.thread.software-acceptance",
            "version" => 1,
            "lanes" => %{"normal" => normal, "sanitized" => sanitized} = lanes
          }}
         when map_size(lanes) == 2 <- Jason.decode(bytes),
         true <- Enum.all?([normal, sanitized], &lane?/1) do
      {:ok, lanes}
    else
      _ -> {:error, :invalid_software_inventory}
    end
  end

  defp lane?(%{"paths" => paths, "required" => [_ | _] = required} = lane) do
    map_size(lane) == 2 and is_list(paths) and Enum.all?(paths, &is_binary/1) and
      valid_inventory?(required)
  end

  defp lane?(_), do: false

  @doc "Requires distinct, nonempty pairs of module and test names."
  @spec valid_inventory?(list()) :: boolean()
  def valid_inventory?(required) do
    required != [] and Enum.all?(required, &identifier?/1) and
      length(Enum.uniq_by(required, &{&1["module"], &1["name"]})) == length(required)
  end

  defp identifier?(%{"module" => module, "name" => name})
       when byte_size(module) > 0 and byte_size(name) > 0,
       do: true

  defp identifier?(_), do: false

  @doc "Binds the programs, test assets and build configuration used by a software run."
  @spec source(Path.t()) :: map()
  def source(root) do
    trees =
      Map.new(~w(lib priv/openthread test priv/fixtures), fn path ->
        {:ok, hash} = Source.tree_digest(Path.join(root, path))
        {path, hash}
      end)

    Enum.reduce(~w(mix.exs mix.lock), trees, fn file, hashes ->
      {:ok, hash} = Source.digest(Path.join(root, file))
      Map.put(hashes, file, hash)
    end)
  end

  @doc "Identifies the system and runtime of the current run."
  @spec toolchain() :: %{String.t() => String.t()}
  def toolchain do
    release = System.otp_release()
    otp_file = Path.join([to_string(:code.root_dir()), "releases", release, "OTP_VERSION"])

    %{
      "elixir" => System.version(),
      "otp" => String.trim(File.read!(otp_file)),
      "architecture" => to_string(:erlang.system_info(:system_architecture))
    }
  end
end
