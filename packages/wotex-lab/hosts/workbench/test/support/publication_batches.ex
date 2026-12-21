defmodule WotexLabWorkbench.Test.PublicationBatches do
  @moduledoc false

  @size 64
  @widths [320, 1280]

  @doc "Assigns a fixed route order to each bounded browser run."
  @spec split!([map()]) :: [[map()]]
  def split!(routes) do
    names = Enum.map(routes, &Map.fetch!(&1, "route"))

    unless names != [] and Enum.all?(names, &is_binary/1) and
             MapSet.size(MapSet.new(names)) == length(names) do
      raise ArgumentError, "empty or ambiguous route inventory"
    end

    routes
    |> Enum.sort_by(& &1["route"])
    |> Enum.chunk_every(@size)
  end

  @doc "Records one completed width without overwriting an earlier result."
  @spec record!(Path.t(), map(), pos_integer(), pos_integer()) :: :ok
  def record!(directory, ctx, index, width) do
    {name, bytes} = entry(ctx, index, width)
    File.write!(Path.join(directory, name), bytes, [:binary, :exclusive])
  end

  @doc "Checks both widths against the entire inventory of one publication."
  @spec verify!(Path.t(), map()) :: :ok
  def verify!(directory, ctx) do
    expected =
      for index <- 1..length(ctx.batches), width <- @widths, into: %{} do
        entry(ctx, index, width)
      end

    if Enum.sort(File.ls!(directory)) != Enum.sort(Map.keys(expected)) do
      raise ArgumentError, "missing or extra publication batch"
    end

    for {name, bytes} <- expected do
      file = Path.join(directory, name)
      size = byte_size(bytes)

      with {:ok, %{type: :regular, size: ^size, links: 1}} <- File.lstat(file),
           {:ok, ^bytes} <- File.read(file) do
        :ok
      else
        _ -> raise ArgumentError, "publication batch mismatch at #{name}"
      end
    end

    :ok
  end

  defp entry(ctx, index, width) when width in @widths and index > 0 do
    pages = Enum.fetch!(ctx.batches, index - 1)

    body = %{
      "schema" => "wotex.documentation-browser-batch@1",
      "cohort" => ctx.cohort,
      "publication" => ctx.publication,
      "index" => index,
      "batches" => length(ctx.batches),
      "width" => width,
      "routes" => Enum.map(pages, &Map.fetch!(&1, "route"))
    }

    {"#{index}-#{width}.json", JSON.encode!(qualify(body, ctx))}
  end

  defp qualify(body, %{full_height: %{theme: theme, prefix: prefix}}) do
    Map.merge(body, %{
      "schema" => "wotex.documentation-height-batch@1",
      "prefixed_publication" => prefix,
      "theme" => theme,
      "browser" => "firefox"
    })
  end

  defp qualify(body, _), do: body
end
