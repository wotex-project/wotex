defmodule WotexLabWorkbenchWeb.WorkbenchLive.IslandEvents do
  @moduledoc """
  Handles the events of the Svelte parts of the page.

  Part of `WotexLabWorkbenchWeb.WorkbenchLive`, which receives the events.
  """

  import Phoenix.Component, only: [assign: 2, assign: 3]
  import Phoenix.LiveView, only: [push_event: 3, push_patch: 2]
  import WotexLabWorkbenchWeb.Components.MetricsView, only: [metric_grid: 1]
  import WotexLabWorkbenchWeb.WorkbenchLive.ConnectionEditor, only: [edit_connection: 3]
  import WotexLabWorkbenchWeb.WorkbenchLive.Feedback, only: [deny: 2, reject_event: 2]
  import WotexLabWorkbenchWeb.WorkbenchLive.Pins, only: [change_board: 2, pin_action: 3]
  import WotexLabWorkbenchWeb.WorkbenchLive.RoomState, only: [refresh: 1, revise_islands: 1]
  import WotexLabWorkbenchWeb.WorkbenchLive.SavedView, only: [retain_presentation: 3]

  import WotexLabWorkbenchWeb.WorkbenchLive.Selection,
    only: [canvas_ids: 1, open_canvas_tool: 2, select_canvas_node: 2]

  import WotexLabWorkbenchWeb.WorkbenchLive.ThingOperations,
    only: [property_failure: 5, thing_operation: 4]

  alias Phoenix.LiveView.Socket
  alias Wotex.Lab.Error
  alias WotexLabWorkbench.{Board, Canvas, Connections, ThingProperties}
  alias WotexLabWorkbenchWeb.{Islands, Scope}

  @doc "Sends the complete state of one part again."
  @spec resync_island(Socket.t(), term()) :: {:noreply, Socket.t()} | {:reply, map(), Socket.t()}
  def resync_island(socket, instance_id) do
    with {:ok, scope} <- Scope.verify(socket),
         {:ok, descriptor} <- island_descriptor(socket, scope.session_id, instance_id),
         {:ok, snapshot} <-
           Islands.snapshot(
             descriptor,
             socket.assigns.island_revision,
             socket.assigns.island_generation
           ) do
      {:noreply,
       socket
       |> assign(:scope, scope)
       |> push_event("wotex:island:#{instance_id}:snapshot", snapshot)}
    else
      {:error, %Error{} = error} -> {:reply, %{"status" => "rejected"}, deny(socket, error)}
      _ -> {:reply, %{"status" => "rejected"}, socket}
    end
  end

  @doc "Checks an event of one part and handles it."
  @spec admit_island_event(Socket.t(), term(), map()) :: {:reply, map(), Socket.t()}
  def admit_island_event(socket, instance_id, payload) do
    with {:ok, scope} <- Scope.verify(socket),
         {:ok, descriptor} <- island_descriptor(socket, scope.session_id, instance_id),
         true <- payload["client_revision"] == to_string(socket.assigns.island_revision),
         {:ok, event} <- Islands.validate_event(descriptor.component, instance_id, payload) do
      acknowledge_island_event(assign(socket, :scope, scope), descriptor.component, event)
    else
      {:error, %Error{} = error} -> {:reply, %{"status" => "rejected"}, deny(socket, error)}
      _ -> {:reply, %{"status" => "rejected"}, socket}
    end
  end

  defp acknowledge_island_event(socket, "canvas", %{
         "event" => "inspect_connection",
         "payload" => %{"id" => id}
       }) do
    case edit_connection(socket, id, :retain) do
      {:ok, socket} -> {:reply, %{"status" => "accepted"}, socket}
      _ -> {:reply, %{"status" => "rejected"}, socket}
    end
  end

  defp acknowledge_island_event(socket, "canvas", %{
         "event" => "propose_connection",
         "payload" => %{"connection" => raw}
       }) do
    with {:ok, scope} <- Scope.verify(socket),
         true <- is_pid(scope.room) and Process.alive?(scope.room) do
      socket =
        socket
        |> assign(:scope, scope)
        |> refresh()

      ids = canvas_ids(socket)

      with true <- is_map(raw) and raw["source"] in ids and raw["target"] in ids,
           {:ok, draft} <-
             Connections.gesture(socket.assigns.connection_state, socket.assigns.things, raw) do
        {:reply, %{"status" => "accepted"},
         socket
         |> assign(
           connection_draft: draft,
           connection_room: scope.room,
           connection_editing: true,
           connection_error: nil,
           connections_open: true,
           sidebar_open: false
         )
         |> push_patch(to: "/things?panel=connections")}
      else
        _ -> {:reply, %{"status" => "rejected"}, socket}
      end
    else
      _ -> {:reply, %{"status" => "rejected"}, socket}
    end
  end

  defp acknowledge_island_event(socket, "canvas", %{
         "event" => "inspect",
         "payload" => %{"id" => id}
       }) do
    case select_canvas_node(socket, id) do
      {:ok, socket} -> {:reply, %{"status" => "accepted"}, socket}
      {:error, error} -> {:reply, %{"status" => "rejected"}, deny(socket, error)}
      :error -> {:reply, %{"status" => "rejected"}, socket}
    end
  end

  defp acknowledge_island_event(socket, "canvas", %{"event" => "open", "payload" => %{"id" => id}}) do
    case open_canvas_tool(socket, id) do
      {:ok, socket} -> {:reply, %{"status" => "accepted"}, socket}
      {:error, error} -> {:reply, %{"status" => "rejected"}, deny(socket, error)}
      :error -> {:reply, %{"status" => "rejected"}, socket}
    end
  end

  defp acknowledge_island_event(socket, "canvas", %{"event" => event, "payload" => %{"id" => id}})
       when event in ~w(read observe pause statistics sources) do
    case Enum.find(socket.assigns.things, &(Canvas.id(&1) == id)) do
      nil ->
        {:reply, %{"status" => "rejected"}, socket}

      thing ->
        result =
          if event in ~w(statistics sources) do
            case select_canvas_node(socket, id) do
              {:ok, socket} ->
                {:ok,
                 assign(
                   socket,
                   :thing_panel,
                   if(event == "statistics", do: :statistics, else: :sources)
                 )}

              error ->
                error
            end
          else
            thing_operation(socket, event, thing.key, ThingProperties.primary(thing))
          end

        case result do
          {:ok, socket} ->
            socket = assign(socket, :canvas_selection, id)
            {:reply, %{"status" => "accepted"}, revise_islands(socket)}

          {:error, error} ->
            {:reply, %{"status" => "rejected", "feedback" => "host"},
             property_failure(socket, event, thing.key, ThingProperties.primary(thing), error)}

          _ ->
            {:reply, %{"status" => "rejected"}, socket}
        end
    end
  end

  defp acknowledge_island_event(socket, "canvas", %{
         "event" => "open_documentation",
         "payload" => %{"view" => %{"layout" => layout, "selection" => selected} = view}
       })
       when map_size(view) == 2 do
    ids = canvas_ids(socket)

    with true <- selected == "" or selected in ids,
         {:ok, _} <- Board.change(socket.assigns.board, {:layout, layout, ids}),
         {:ok, socket} <-
           retain_presentation(socket, layout, if(selected == "", do: nil, else: selected)) do
      {:reply, %{"status" => "accepted"}, socket}
    else
      {:error, error} -> rejected_island(socket, error)
      _ -> {:reply, %{"status" => "rejected"}, socket}
    end
  end

  defp acknowledge_island_event(socket, "canvas", %{"event" => "open_documentation"}),
    do: {:reply, %{"status" => "rejected"}, socket}

  defp acknowledge_island_event(socket, "canvas", %{
         "event" => "save_layout",
         "payload" => %{"layout" => layout}
       }) do
    ids =
      Enum.map(
        Canvas.props(
          socket.assigns.things,
          socket.assigns.runs,
          socket.assigns.canvas_readings,
          nil,
          socket.assigns.connection_state
        )[
          "nodes"
        ],
        & &1["id"]
      )

    case change_board(socket, {:layout, layout, ids}) do
      {:ok, socket} -> {:reply, %{"status" => "accepted"}, socket}
      {:error, error} -> rejected_island(socket, error)
    end
  end

  defp acknowledge_island_event(socket, "canvas", %{"event" => event, "payload" => %{"id" => id}})
       when event in ~w(pin_refresh pin_pause pin_resume pin_remove pin_open_run) do
    case pin_action(socket, event, id) do
      {:ok, socket} -> {:reply, %{"status" => "accepted"}, socket}
      {:error, error} -> rejected_island(socket, error)
    end
  end

  defp acknowledge_island_event(socket, _, %{"command_id" => nil}) do
    {:reply, %{"status" => "accepted"}, socket}
  end

  defp acknowledge_island_event(socket, _, %{"command_id" => command_id}) do
    if command_id in socket.assigns.island_commands do
      {:reply, %{"status" => "duplicate"}, socket}
    else
      commands = Enum.take([command_id | socket.assigns.island_commands], 64)
      {:reply, %{"status" => "accepted"}, assign(socket, :island_commands, commands)}
    end
  end

  defp rejected_island(socket, error) do
    {:noreply, socket} = reject_event(socket, error)
    {:reply, %{"status" => "rejected"}, socket}
  end

  defp island_descriptor(socket, session_id, instance_id) do
    contextual =
      case socket.assigns.live_action do
        :run ->
          chart_descriptors(socket.assigns.charts, session_id)

        :metrics ->
          [metric_grid_descriptor(socket.assigns.metrics, session_id)]

        _ ->
          []
      end

    canvas = %{
      component: "canvas",
      id: Islands.id(session_id, "connected-things"),
      props:
        Canvas.props(
          socket.assigns.things,
          socket.assigns.runs,
          socket.assigns.canvas_readings,
          socket.assigns.canvas_selection,
          socket.assigns.connection_state
        )
        |> Board.decorate(socket.assigns.board, socket.assigns.active_pins)
    }

    descriptors = [canvas | contextual]

    case Enum.find(descriptors, &(&1 && &1.id == instance_id)) do
      nil -> {:error, :unknown_island}
      descriptor -> {:ok, descriptor}
    end
  end

  defp chart_descriptors(charts, session_id) do
    charts
    |> Enum.with_index()
    |> Enum.map(fn {chart, index} ->
      %{
        component: "chart",
        id: Islands.id(session_id, "run-chart-#{index}"),
        props: Islands.chart_props(chart)
      }
    end)
  end

  defp metric_grid_descriptor(nil, _), do: nil

  defp metric_grid_descriptor(metrics, session_id) do
    {columns, rows} = metric_grid(metrics)

    %{
      component: "data-grid",
      id: Islands.id(session_id, "metric-samples"),
      props: Islands.data_grid_props("Bounded session metric samples", columns, rows)
    }
  end
end
