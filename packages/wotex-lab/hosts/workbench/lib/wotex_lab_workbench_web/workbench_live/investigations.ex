defmodule WotexLabWorkbenchWeb.WorkbenchLive.Investigations do
  @moduledoc """
  Asks a question about a run or its metrics.

  Part of `WotexLabWorkbenchWeb.WorkbenchLive`, which receives the events.
  """

  import Phoenix.Component, only: [assign: 2, assign: 3]
  import WotexLabWorkbenchWeb.WorkbenchLive.RoomCalls, only: [safe: 2]

  alias Phoenix.LiveView.Socket
  alias WotexLabWorkbench.Investigation.{Answer, Broker, Provider, RunContext}
  alias WotexLabWorkbench.Room

  @doc "Finds the run that the question is about. On the metrics page there may be none."
  @spec investigation_context(Socket.t(), map()) ::
          {:ok, map() | nil, map() | nil} | {:error, :no_run}
  def investigation_context(socket, scope) do
    runs = safe(fn -> Room.runs(scope.room) end, [])
    selected_id = if(socket.assigns.live_action in [:run, :evidence], do: socket.assigns[:run_id])

    case RunContext.select(runs, selected_id) do
      {:error, :no_run} when socket.assigns.live_action == :metrics -> {:ok, nil, nil}
      other -> other
    end
  end

  @doc "Stops a running question when the user leaves. The text of the question stays."
  @spec cancel_investigation_on_navigation(Socket.t()) :: Socket.t()
  def cancel_investigation_on_navigation(
        %{assigns: %{investigation: %{state: :running, request: request}}} = socket
      ) do
    _ = Broker.cancel(request)

    socket
    |> assign(:investigation, %{investigation_state() | prompt: socket.assigns.investigation.prompt})
    |> assign(answer: nil, investigation_results: [], investigation_room: nil)
  end

  def cancel_investigation_on_navigation(socket), do: socket

  @doc "Says whether a question can be asked now."
  @spec investigation_state() :: map()
  def investigation_state do
    case Broker.status() do
      %{running: true} -> %{state: :busy, request: nil, prompt: ""}
      %{running: false} -> %{state: :idle, request: nil, prompt: ""}
      _ -> %{state: :disabled, request: nil, prompt: ""}
    end
  end

  @doc "Shows why there is no answer."
  @spec investigation_failure(Socket.t(), term()) :: Socket.t()
  def investigation_failure(socket, reason) do
    answer = Answer.from_result({:error, reason}, provider_status())
    investigation = %{investigation_state() | prompt: socket.assigns.investigation.prompt}
    assign(socket, answer: answer, investigation: investigation, investigation_results: [])
  end

  @doc "Says whether the question is text of at most 512 characters."
  @spec valid_prompt?(term()) :: boolean()
  def valid_prompt?(prompt),
    do:
      is_binary(prompt) and String.valid?(prompt) and byte_size(prompt) <= 4_096 and
        String.length(prompt) <= 512

  @doc "Keeps the text of the question."
  @spec put_prompt(Socket.t(), String.t()) :: Socket.t()
  def put_prompt(socket, prompt),
    do: assign(socket, :investigation, %{socket.assigns.investigation | prompt: prompt})

  @doc "Checks the question. An empty one is an error."
  @spec admit_prompt(term()) :: :ok | {:error, :invalid_prompt}
  def admit_prompt(prompt),
    do:
      if(valid_prompt?(prompt) and String.trim(prompt) != "",
        do: :ok,
        else: {:error, :invalid_prompt}
      )

  @doc "Checks that no other question is running."
  @spec investigation_available() :: :ok | {:error, atom()}
  def investigation_available do
    case Broker.status() do
      %{running: false} -> :ok
      %{running: true} -> {:error, :investigation_busy}
      _ -> {:error, :investigation_disabled}
    end
  end

  @doc "The text below the question on the metrics page."
  @spec metrics_prompt_reason(map(), term()) :: String.t()
  def metrics_prompt_reason(%{state: :idle}, nil), do: "Start a room to ask about its metrics."

  def metrics_prompt_reason(%{state: :idle}, _), do: "Room history · last 5 min"

  def metrics_prompt_reason(%{state: :running}, _), do: "Investigating…"

  def metrics_prompt_reason(%{state: :busy}, _),
    do: "Investigation busy. Edit the question to retry."

  def metrics_prompt_reason(_, _), do: "Provider unavailable. Use Build query."

  @doc "The metrics that belong to an answer, at most eight."
  @spec investigation_results(term()) :: [map()]
  def investigation_results({:ok, %{metric_results: results}}) when is_list(results),
    do: Enum.take(results, 8)

  def investigation_results(_), do: []

  @doc "Links the sources of an answer to the metrics on the page."
  @spec link_metric_sources(map(), [map()]) :: map()
  def link_metric_sources(answer, results) do
    destinations =
      for {history, index} <- Enum.with_index(results),
          panel <- history.panels,
          digest <- panel.digests,
          into: %{},
          do: {"Recorded evidence " <> digest, "#investigation-metric-#{index}"}

    %{
      answer
      | sources:
          Enum.map(answer.sources, fn source ->
            case Map.fetch(destinations, source.label) do
              {:ok, href} -> %{source | href: href}
              :error -> source
            end
          end)
    }
  end

  @doc "Says which AI provider is used."
  @spec provider_status() :: map()
  def provider_status do
    Provider.status()
  catch
    :exit, _ -> %{}
  end
end
