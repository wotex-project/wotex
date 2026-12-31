defmodule Wotex.Lab.Check.ReferenceServices do
  @moduledoc false

  # A daemon-owned container is not a descendant of the Mix process.
  # The parent owns a fresh label and broker directory for each suite.
  @root "WOTEX_LAB_REFERENCE_SERVICES"
  @label "wotex-lab-reference"
  @max_containers 32
  @broker "eclipse-mosquitto:2@sha256:fa12172a051310efe5bcb7a6a11b77bd5faacb82cbacd7742aa758bf024fd8e4"
  @database "greptime/greptimedb:v1.1.4@sha256:9726587eac95d0360755254cd59a528dbf48abfdf268478aea6a644f62afe44c"

  @typep docker :: ([String.t()] -> binary())
  @typep env :: %{String.t() => String.t() | nil}

  @spec images() :: %{broker: String.t(), greptime: String.t()}
  def images, do: %{broker: @broker, greptime: @database}

  @spec fixtures(map()) :: %{String.t() => String.t()}
  def fixtures(lanes) do
    for {lane, image} <- images(), Map.fetch!(lanes, lane), into: %{} do
      [_, digest] = String.split(image, "@")
      {"#{lane}-image", digest}
    end
  end

  @spec run!(Path.t(), env(), docker(), (env() -> result)) :: result when result: var
  def run!(work, env, docker, suite) do
    case selected(env) do
      [] ->
        suite.(Map.put(env, @root, nil))

      images ->
        id = "services-" <> Base.encode16(:crypto.strong_rand_bytes(16), case: :lower)
        root = Path.expand(id, work)
        File.mkdir!(root)

        try do
          File.chmod!(root, 0o700)
          guarded(root, env, suite, fn -> verify!(docker, id, images) end)
        after
          File.rm_rf!(root)
        end
    end
  end

  defp selected(env) do
    broker = if env["WOTEX_LAB_BROKER"] == "1", do: [@broker], else: []
    database = if env["WOTEX_LAB_GREPTIME"] == "1", do: [@database], else: []
    broker ++ database
  end

  defp guarded(root, env, suite, verify) do
    suite.(Map.put(env, @root, root))
  after
    verify.()
  end

  defp verify!(docker, owner, images) do
    case list!(docker, owner) do
      [] ->
        :ok

      ids ->
        # Recheck immutable IDs and the exact label at the point of removal.
        # A name can be reused. A matching image alone confers no ownership.
        verify_identity!(ids, docker, owner, images)
        docker.(["rm", "--force", "--volumes" | ids])

        if list!(docker, owner) == [] do
          raise "reference fixture outlived its test suite and was removed"
        else
          raise "reference fixture survived removal"
        end
    end
  end

  defp list!(docker, owner) do
    args = ["ps", "--all", "--quiet", "--no-trunc", "--filter", "label=#{@label}=#{owner}"]
    ids = lines(docker.(args))

    unless length(ids) <= @max_containers and ids == Enum.uniq(ids) and
             Enum.all?(ids, &Regex.match?(~r/\A[a-f0-9]{64}\z/, &1)) do
      raise "invalid reference fixture inventory"
    end

    ids
  end

  defp verify_identity!(ids, docker, owner, images) do
    format = ~s({{.Id}} {{index .Config.Labels "#{@label}"}} {{.Config.Image}})
    rows = lines(docker.(["inspect", "--type", "container", "--format", format | ids]))

    matched? =
      Enum.all?(Enum.zip(ids, rows), fn {id, row} ->
        Enum.any?(images, &(row == "#{id} #{owner} #{&1}"))
      end)

    unless matched? and length(rows) == length(ids) do
      raise "reference fixture ownership mismatch"
    end
  end

  defp lines(""), do: []
  defp lines(data), do: String.split(String.replace_suffix(data, "\n", ""), "\n")
end
