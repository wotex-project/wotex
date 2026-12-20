defmodule WotexLabWorkbench.Storybook.DesignContract do
  @moduledoc "Shared design identities exposed by the Workbench's live catalogue."

  alias Wotex.Lab.Island.{CanonicalJSON, Snapshot}

  @schema "wotex-design-system-contract/v1"
  @components %{
    "reporting-chart" => "chart",
    "data-grid" => "data-grid",
    "navigation-tabs" => "tabs"
  }
  @max_bytes 65_536
  @review_states ~w(loading empty denied stale disconnected reconnecting invalid pending unknown accepted)

  @doc "Returns the shared production identities and the Wotex theme identity."
  @spec current() :: map()
  def current,
    do: Map.put(Wotex.Lab.DesignSystem.contract(), "schema_version", @schema)

  @doc "Loads a bounded generated fixture from this host's own artifact, without fallback data."
  @spec fixture(String.t(), Path.t()) :: {:ok, Snapshot.t()} | {:error, :invalid_story_fixture}
  def fixture(id, path \\ Application.app_dir(:wotex_lab_workbench, "priv/seeds/islands.json")) do
    with {:ok, component} <- Map.fetch(@components, id),
         {:ok, %{type: :regular, size: size}} when size <= @max_bytes <- File.lstat(path),
         {:ok, bytes} <- read_bounded(path),
         {:ok, %{} = catalogue} <- JSON.decode(bytes),
         %{} = states <- Map.get(catalogue, component),
         %{} = payload <- Map.get(states, "connected"),
         {:ok, snapshot} <- Snapshot.new(component, "storybook--#{id}", payload),
         {:ok, _} <- Snapshot.encode_inline(snapshot) do
      {:ok, snapshot}
    else
      _ -> {:error, :invalid_story_fixture}
    end
  end

  @doc "Reads the complete, ordered set of inert review examples used by both catalogues."
  @spec review_examples(Path.t()) :: {:ok, [map()]} | {:error, :invalid_story_fixture}
  def review_examples(
        path \\ Application.app_dir(:wotex_lab_workbench, "priv/seeds/components.json")
      ) do
    with true <- is_binary(path),
         {:ok, %{type: :regular, size: size}} when size <= @max_bytes <- File.lstat(path),
         {:ok, bytes} <- read_bounded(path),
         {:ok, %{"review" => %{"States" => rows} = review}}
         when map_size(review) == 1 and is_list(rows) <-
           Wotex.JSON.decode(bytes, max_bytes: @max_bytes),
         true <- length(rows) == length(@review_states),
         true <- Enum.all?(Enum.zip(@review_states, rows), &review?/1) do
      {:ok, rows}
    else
      _ -> {:error, :invalid_story_fixture}
    end
  end

  defp review?({state, %{"id" => id, "digest" => digest, "payload" => payload} = row})
       when map_size(row) == 3 do
    with %{"local" => local, "snapshot" => snapshot} when map_size(payload) == 2 <- payload,
         true <- local == %{"draft" => "", "details" => false},
         true <- id == "review-" <> state,
         true <- snapshot?(state, snapshot) do
      CanonicalJSON.digest(payload) == {:ok, digest}
    else
      _ -> false
    end
  end

  defp review?(_), do: false

  defp snapshot?(
         state,
         %{
           "state" => state,
           "run" => run,
           "title" => title,
           "message" => message,
           "revision" => revision,
           "connected" => connected,
           "proposal" => proposal,
           "command" => command
         } = snapshot
       )
       when map_size(snapshot) == 8 and is_binary(run) and is_integer(revision) and revision > 0 do
    online = state not in ["disconnected", "reconnecting", "unknown"]

    Enum.all?([run, title, message], &(is_binary(&1) and byte_size(&1) in 1..128)) and
      connected == online and
      proposal?(state, proposal) and command?(state, command)
  end

  defp snapshot?(_, _), do: false

  defp proposal?(state, value) when state in ["loading", "empty"], do: is_nil(value)

  defp proposal?(_, %{"thing" => thing, "action" => action, "input" => input} = proposal)
       when map_size(proposal) == 3,
       do: Enum.all?([thing, action, input], &(is_binary(&1) and byte_size(&1) in 1..128))

  defp proposal?(_, _), do: false

  defp command?(state, command) when state in ["pending", "unknown", "accepted"],
    do: is_binary(command) and byte_size(command) in 1..64

  defp command?(_, command), do: is_nil(command)

  defp read_bounded(path) do
    case File.open(path, [:read, :binary], &IO.binread(&1, @max_bytes + 1)) do
      {:ok, bytes} when is_binary(bytes) and byte_size(bytes) <= @max_bytes -> {:ok, bytes}
      _ -> {:error, :invalid_story_fixture}
    end
  end
end
