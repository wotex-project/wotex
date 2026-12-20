defmodule WotexLabWorkbench.Sessions do
  @moduledoc """
  The host's session registry: random per-session tokens, expiry and command
  admission.

  A session is opened by the HTTP layer, identified by a random token the
  browser holds in a signed cookie, and verified again on every LiveView
  mount and event. Expired or revoked sessions lose their room: the room
  process is stopped through `Wotex.Lab.stop_child/3`, which discards every
  granted decision and disposable Thing. Rooms are started only through
  `admit/2` for a command that needs one; opening or verifying a session
  starts nothing.

  Requests on this host return a bounded session error if the registry is
  unavailable. An admission still waiting for a room rechecks both deadlines
  and its caller before renewing the session. A timeout does not confirm
  cleanup. Revocation and room shutdown stay queued after a caller leaves.
  """

  use GenServer

  alias Wotex.Lab.Error
  alias WotexLabWorkbench.{Board, Observability.Panels, Presentation, Room, RoomProfiles}

  @commands ~w(start_room run cancel approve read observe configure register query export verify ask)a
  @themes ~w(system light dark contrast)
  @token_bytes 32
  @option_keys ~w(lab ttl_ms sweep_ms max_sessions name room_profiles)a

  @type session :: %{
          id: String.t(),
          token: String.t(),
          created_at: integer(),
          expires_at: integer(),
          theme: String.t(),
          dashboard_panels: [String.t()],
          board: map(),
          presentation: map() | nil,
          room: pid() | nil,
          room_profile: String.t() | nil
        }

  @doc "Commands that may reach a room; every other event is refused."
  @spec commands() :: [atom()]
  def commands, do: @commands

  @doc "Themes a session may store."
  @spec themes() :: [String.t()]
  def themes, do: @themes

  @doc "Starts with `:lab`, session bounds and optional closed `:room_profiles`."
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    with :ok <- validate_options(opts) do
      GenServer.start_link(__MODULE__, opts, name: Keyword.get(opts, :name, __MODULE__))
    end
  end

  @doc "Opens a session and returns it with its fresh token."
  @spec open(GenServer.server()) :: {:ok, session()} | {:error, Error.t()}
  def open(server \\ __MODULE__), do: request(server, :open)

  @doc "Verifies a token and returns the live session without extending it."
  @spec verify(GenServer.server(), term()) :: {:ok, session()} | {:error, Error.t()}
  def verify(server \\ __MODULE__, token), do: request(server, {:verify, token})

  @doc "Admits a command for a token; a room is started for commands that need one."
  @spec admit(GenServer.server(), term(), atom() | {:start_room, String.t()}) ::
          {:ok, session()} | {:error, Error.t()}
  def admit(server \\ __MODULE__, token, command),
    do: request(server, {:admit, token, command})

  @doc "Lists configured room choices without allocating a room or probing a device."
  @spec room_profiles(GenServer.server(), term()) :: {:ok, [map()]} | {:error, Error.t()}
  def room_profiles(server \\ __MODULE__, token),
    do: request(server, {:room_profiles, token})

  @doc "Ends the expected room and releases its endpoint after owned cleanup."
  @spec end_room(GenServer.server(), term(), pid() | nil) :: {:ok, session()} | {:error, Error.t()}
  def end_room(server \\ __MODULE__, token, room),
    do: request(server, {:end_room, token, room}, 10_000)

  @doc "Stores the theme choice for a session."
  @spec put_theme(GenServer.server(), term(), term()) :: {:ok, session()} | {:error, Error.t()}
  def put_theme(server \\ __MODULE__, token, theme),
    do: request(server, {:theme, token, theme})

  @doc "Stores a closed, bounded metric-panel arrangement for a session."
  @spec put_dashboard(GenServer.server(), term(), term()) ::
          {:ok, session()} | {:error, Error.t()}
  def put_dashboard(server \\ __MODULE__, token, panel_ids),
    do: request(server, {:dashboard, token, panel_ids})

  @doc "Reads the current session's presentation without starting a room or query."
  @spec board(GenServer.server(), term()) :: {:ok, map()} | {:error, Error.t()}
  def board(server \\ __MODULE__, token), do: request(server, {:board, token})

  @doc "Applies a bounded board operation only while the selected room identity still matches."
  @spec change_board(GenServer.server(), term(), pid() | nil, term()) ::
          {:ok, map()} | {:error, Error.t()}
  def change_board(server \\ __MODULE__, token, room, operation),
    do: request(server, {:board, token, room, operation})

  @doc "Retains inert state for a documentation return without renewing the session."
  @spec put_presentation(GenServer.server(), term(), pid() | nil, map()) ::
          :ok | {:error, Error.t()}
  def put_presentation(server \\ __MODULE__, token, room, value),
    do: request(server, {:presentation, token, room, value})

  @doc "Reads or consumes the retained presentation without allocating a room."
  @spec presentation(GenServer.server(), term(), :read | :take) ::
          {:ok, map() | nil} | {:error, Error.t()}
  def presentation(server \\ __MODULE__, token, mode),
    do: request(server, {:presentation, token, mode})

  @doc "Revokes a session and stops its room, discarding pending work."
  @spec revoke(GenServer.server(), term()) :: :ok | {:error, Error.t()}
  def revoke(server \\ __MODULE__, token), do: request(server, {:revoke, token})

  @doc "The number of live sessions."
  @spec count(GenServer.server()) :: non_neg_integer()
  def count(server \\ __MODULE__), do: GenServer.call(server, :count)

  defp request(server, operation, timeout \\ 5_000) do
    GenServer.call(server, {:request, now_ms() + timeout, operation}, timeout)
  catch
    # The exit reason contains the request, including the browser's session token.
    :exit, _ -> unavailable()
  end

  defp unavailable,
    do: {:error, Error.new(:session_unavailable, :session, "session could not be verified")}

  @impl GenServer
  def init(opts) do
    {:ok, profiles} = RoomProfiles.new(Keyword.get(opts, :room_profiles, []))

    state = %{
      profiles: profiles,
      profile_leases: %{},
      lab: Keyword.fetch!(opts, :lab),
      ttl_ms: Keyword.fetch!(opts, :ttl_ms),
      max_sessions: Keyword.fetch!(opts, :max_sessions),
      sweep_ms: Keyword.fetch!(opts, :sweep_ms),
      sessions: %{},
      monitors: %{}
    }

    Process.send_after(self(), :sweep, state.sweep_ms)
    {:ok, state}
  end

  @impl GenServer
  def format_status(status) do
    Map.new(status, fn
      {:state, state} -> {:state, %{session_count: map_size(state.sessions)}}
      {:message, _} -> {:message, :redacted}
      {:reason, _} -> {:reason, :redacted}
      {:log, _} -> {:log, []}
      entry -> entry
    end)
  end

  @impl GenServer
  def handle_call(:count, _, state), do: {:reply, map_size(state.sessions), state}

  def handle_call({:request, deadline, operation}, {caller, _}, state) do
    ticket = {caller, deadline}

    if cleanup?(operation) or current?(ticket, now_ms()),
      do: serve(operation, ticket, state),
      else: {:reply, unavailable(), state}
  end

  defp cleanup?({:end_room, _, _}), do: true
  defp cleanup?({:revoke, _}), do: true
  defp cleanup?(_), do: false

  defp current?({caller, deadline}, now) do
    now < deadline and node(caller) == node() and Process.alive?(caller)
  end

  defp serve(:open, _, state) do
    if map_size(state.sessions) >= state.max_sessions do
      {:reply, {:error, Error.new(:session_limit, :session, "session capacity reached")}, state}
    else
      now = now_ms()
      token = Base.url_encode64(:crypto.strong_rand_bytes(@token_bytes), padding: false)
      id = Base.url_encode64(:crypto.strong_rand_bytes(12), padding: false)

      session = %{
        id: "session-#{id}",
        token: token,
        created_at: now,
        expires_at: now + state.ttl_ms,
        theme: "system",
        dashboard_panels: Panels.defaults(),
        board: Board.empty(),
        presentation: nil,
        room: nil,
        room_profile: nil
      }

      {:reply, {:ok, session}, %{state | sessions: Map.put(state.sessions, token, session)}}
    end
  end

  defp serve({:verify, token}, _, state) do
    case live(state, token) do
      {:ok, session, state} -> {:reply, {:ok, session}, state}
      {:error, error, state} -> {:reply, {:error, error}, state}
    end
  end

  defp serve({:board, token}, _, state) do
    case live(state, token) do
      {:ok, session, state} -> {:reply, {:ok, session.board}, state}
      {:error, error, state} -> {:reply, {:error, error}, state}
    end
  end

  defp serve({:board, token, room, operation}, _, state) do
    with {:ok, session, state} <- live(state, token),
         true <- session.room == room,
         :ok <- board_room(session, operation),
         {:ok, board} <- change_board_value(session, operation) do
      session = %{session | board: board}
      {:reply, {:ok, board}, put_in(state, [:sessions, token], session)}
    else
      false ->
        {:reply, {:error, Error.new(:room_changed, :session, "room identity changed")}, state}

      {:error, %Error{} = error} ->
        {:reply, {:error, error}, state}

      {:error, error, state} ->
        {:reply, {:error, error}, state}
    end
  end

  defp serve({:presentation, token, room, value}, _, state) do
    with {:ok, session, state} <- live(state, token),
         true <- session.room == room,
         {:ok, value} <- Presentation.admit(value) do
      {:reply, :ok, put_in(state, [:sessions, token, :presentation], value)}
    else
      false ->
        {:reply, {:error, Error.new(:room_changed, :session, "room identity changed")}, state}

      {:error, %Error{} = error} ->
        {:reply, {:error, error}, state}

      {:error, error, state} ->
        {:reply, {:error, error}, state}
    end
  end

  defp serve({:presentation, token, mode}, _, state) when mode in [:read, :take] do
    case live(state, token) do
      {:ok, session, state} ->
        next =
          if mode == :take, do: put_in(state, [:sessions, token, :presentation], nil), else: state

        {:reply, {:ok, session.presentation}, next}

      {:error, error, state} ->
        {:reply, {:error, error}, state}
    end
  end

  defp serve({:presentation, _, _}, _, state),
    do:
      {:reply, {:error, Error.new(:invalid_presentation, :workbench, "Unknown restore mode")},
       state}

  defp serve({:room_profiles, token}, _, state) do
    case live(state, token) do
      {:ok, session, state} ->
        {:reply, {:ok, RoomProfiles.choices(state.profiles, state.profile_leases, session.room)},
         state}

      {:error, error, state} ->
        {:reply, {:error, error}, state}
    end
  end

  defp serve({:end_room, token, room}, _, state) do
    case live(state, token) do
      {:ok, %{room: ^room} = session, state} ->
        case stop_room(state, session) do
          :ok ->
            {session, state} = forget_room(state, session)
            {:reply, {:ok, session}, state}

          {:error, error} ->
            {:reply, {:error, error}, state}
        end

      {:ok, _, state} ->
        {:reply, {:error, Error.new(:room_changed, :room, "Room identity changed")}, state}

      {:error, error, state} ->
        {:reply, {:error, error}, state}
    end
  end

  defp serve({:admit, token, {:start_room, id}}, ticket, state) do
    with {:ok, session, state} <- live(state, token),
         {:ok, profile} <- RoomProfiles.fetch(state.profiles, id),
         {:ok, ready, state} <- start_profile_room(state, session, id, profile) do
      finish_admission(state, session, ready, ticket)
    else
      {:error, %Error{} = error} -> {:reply, {:error, error}, state}
      {:error, error, state} -> {:reply, {:error, error}, state}
    end
  end

  defp serve({:admit, token, command}, ticket, state) when command in @commands do
    with {:ok, session, state} <- live(state, token),
         {:ok, ready, state} <- room_for(state, session, command) do
      finish_admission(state, session, ready, ticket)
    else
      {:error, error, state} -> {:reply, {:error, error}, state}
    end
  end

  defp serve({:admit, _, _}, _, state) do
    {:reply, {:error, Error.new(:unknown_command, :session, "command is not admitted")}, state}
  end

  defp serve({:theme, token, theme}, _, state) do
    with {:ok, session, state} <- live(state, token),
         true <- theme in @themes do
      session = %{session | theme: theme}
      {:reply, {:ok, session}, put_in(state, [:sessions, token], session)}
    else
      false ->
        {:reply, {:error, Error.new(:invalid_theme, :session, "theme is not known")}, state}

      {:error, error, state} ->
        {:reply, {:error, error}, state}
    end
  end

  defp serve({:dashboard, token, panel_ids}, _, state) do
    with {:ok, session, state} <- live(state, token),
         {:ok, panels} <- Panels.select(panel_ids) do
      session = %{session | dashboard_panels: Enum.map(panels, & &1.id)}
      {:reply, {:ok, session}, put_in(state, [:sessions, token], session)}
    else
      {:error, %Error{} = error} -> {:reply, {:error, error}, state}
      {:error, error, state} -> {:reply, {:error, error}, state}
    end
  end

  defp serve({:revoke, token}, _, state) do
    case Map.fetch(state.sessions, token) do
      {:ok, session} -> {:reply, :ok, drop(state, session)}
      :error -> {:reply, {:error, unknown()}, state}
    end
  end

  @impl GenServer
  def handle_info(:sweep, state) do
    now = now_ms()

    state =
      state.sessions
      |> Map.values()
      |> Enum.filter(&(&1.expires_at <= now))
      |> Enum.reduce(state, fn session, acc -> drop(acc, session) end)

    Process.send_after(self(), :sweep, state.sweep_ms)
    {:noreply, state}
  end

  def handle_info({:DOWN, monitor, :process, pid, _}, state) do
    case Map.pop(state.monitors, monitor) do
      {nil, _} ->
        {:noreply, state}

      {{token, ^pid, children}, monitors} ->
        if Process.alive?(pid) do
          {:noreply, state}
        else
          stop_children(state.lab, children)

          case Map.fetch(state.sessions, token) do
            {:ok, %{room: ^pid} = session} ->
              {_, state} = forget_room(%{state | monitors: monitors}, session)
              {:noreply, state}

            _ ->
              state = release_profile(%{state | monitors: monitors}, pid)
              {:noreply, state}
          end
        end

      _ ->
        {:noreply, state}
    end
  end

  defp finish_admission(state, previous, ready, ticket) do
    now = now_ms()

    cond do
      now >= previous.expires_at ->
        {:reply, {:error, expired()}, drop(state, ready)}

      not current?(ticket, now) ->
        {:reply, unavailable(), discard_new_room(state, previous, ready)}

      true ->
        session = %{ready | expires_at: now + state.ttl_ms}
        {:reply, {:ok, session}, put_in(state, [:sessions, session.token], session)}
    end
  end

  defp discard_new_room(state, %{room: nil} = previous, %{room: room} = ready)
       when is_pid(room) do
    case stop_room(state, ready) do
      :ok ->
        state = release_profile(state, room)
        put_in(state, [:sessions, previous.token], previous)

      {:error, _} ->
        drop(state, ready)
    end
  end

  defp discard_new_room(state, _, _), do: state

  defp expired, do: Error.new(:expired_session, :session, "session expired")

  defp live(state, token) when is_binary(token) and byte_size(token) <= 128 do
    case Map.fetch(state.sessions, token) do
      {:ok, session} ->
        if session.expires_at > now_ms() do
          {session, state} = reconcile_room(state, session)
          {:ok, session, state}
        else
          {:error, expired(), drop(state, session)}
        end

      :error ->
        {:error, unknown(), state}
    end
  end

  defp live(state, _),
    do: {:error, Error.new(:invalid_token, :session, "session token is malformed"), state}

  defp change_board_value(session, {:pin_run, id, digest, index, query})
       when is_binary(id) and is_binary(digest) and is_pid(session.room) do
    with {:ok, run} <- fetch_pin_run(session.room, id),
         true <- run.record_digest == digest do
      Board.change(session.board, {:pin_run, run, index, query})
    else
      _ ->
        {:error,
         Error.new(:stale_run_pin, :session, "Run result changed; reopen it before pinning")}
    end
  end

  defp change_board_value(_, operation)
       when is_tuple(operation) and tuple_size(operation) > 0 and elem(operation, 0) == :pin_run,
       do: {:error, Error.new(:invalid_board_operation, :session, "Run pin request is malformed")}

  defp change_board_value(session, operation), do: Board.change(session.board, operation)

  defp fetch_pin_run(room, id) do
    Room.fetch_run(room, id)
  catch
    :exit, _ -> {:error, :unavailable}
  end

  defp board_room(%{room: room}, operation)
       when is_tuple(operation) and tuple_size(operation) > 0 and
              elem(operation, 0) in [:pin, :refresh, :pin_run] do
    if is_pid(room) and Process.alive?(room),
      do: :ok,
      else: {:error, Error.new(:no_room, :session, "Room is unavailable")}
  end

  defp board_room(_, _), do: :ok

  defp room_for(state, %{room: pid} = session, _) when is_pid(pid),
    do: {:ok, session, state}

  defp room_for(state, session, command) when command in [:start_room, :run, :read, :verify],
    do: start_profile_room(state, session, "loopback", :loopback)

  defp room_for(state, _, _),
    do: {:error, Error.new(:no_room, :session, "start a room first"), state}

  defp start_profile_room(state, %{room: pid, room_profile: id} = session, id, _)
       when is_pid(pid), do: {:ok, session, state}

  defp start_profile_room(state, %{room: pid}, _, _) when is_pid(pid),
    do:
      {:error,
       Error.new(:room_exists, :room, "End the current room before choosing another profile"),
       state}

  defp start_profile_room(state, session, id, profile) do
    if Map.has_key?(state.profile_leases, id),
      do: {:error, Error.new(:room_profile_busy, :room, "Room profile is in use"), state},
      else: start_room(state, session, id, profile)
  end

  defp start_room(state, session, id, profile) do
    case Wotex.Lab.start_child(
           state.lab,
           :sessions,
           {Room, id: session.id, lab: state.lab, profile: profile, registry: self()}
         ) do
      {:ok, pid} ->
        children = Room.owned_children(pid)
        monitor = Process.monitor(pid)
        session = %{session | room: pid, room_profile: id}

        {:ok, session,
         %{
           state
           | profile_leases:
               if(id == "loopback",
                 do: state.profile_leases,
                 else:
                   Map.put(state.profile_leases, id, %{
                     room: pid,
                     children: children
                   })
               ),
             monitors: Map.put(state.monitors, monitor, {session.token, pid, children}),
             sessions: Map.put(state.sessions, session.token, session)
         }}

      {:error, reason} ->
        {:error,
         Error.new(:room_unavailable, :session, "room could not start",
           details: %{reason: reason_code(reason)}
         ), state}
    end
  end

  defp drop(state, session) do
    if is_pid(session.room) do
      _ = Wotex.Lab.stop_child(state.lab, :sessions, session.room)
    end

    monitors =
      state.monitors
      |> Enum.reject(fn {_, {token, pid, _}} ->
        token == session.token and not Process.alive?(pid)
      end)
      |> Map.new()

    {_, state} = forget_room(%{state | monitors: monitors}, session)
    %{state | sessions: Map.delete(state.sessions, session.token)}
  end

  defp stop_room(state, %{room: room}) when is_pid(room) do
    if Process.alive?(room), do: Wotex.Lab.stop_child(state.lab, :sessions, room)

    if Process.alive?(room),
      do: {:error, Error.new(:cleanup_unconfirmed, :room, "Room cleanup is unconfirmed")},
      else: :ok
  catch
    :exit, _ -> {:error, Error.new(:cleanup_unconfirmed, :room, "Room cleanup is unconfirmed")}
  end

  defp stop_room(_, _), do: :ok

  defp forget_room(state, session) do
    state = release_profile(state, session.room)

    session = %{
      session
      | room: nil,
        room_profile: nil,
        board: Board.clear_results(session.board),
        presentation: nil
    }

    {session, %{state | sessions: Map.put(state.sessions, session.token, session)}}
  end

  defp reconcile_room(state, %{room: room} = session) when is_pid(room) do
    if Process.alive?(room), do: {session, state}, else: forget_room(state, session)
  end

  defp reconcile_room(state, session), do: {session, state}

  defp release_profile(state, room) do
    leases =
      Map.reject(state.profile_leases, fn {_, lease} ->
        if lease.room == room and not Process.alive?(room) do
          stop_children(state.lab, lease.children)
        else
          false
        end
      end)

    %{state | profile_leases: leases}
  end

  defp stop_children(lab, children) do
    Enum.each(children, fn {role, pid} ->
      if Process.alive?(pid), do: Wotex.Lab.stop_child(lab, role, pid)
    end)

    Enum.all?(children, fn {_, pid} -> not Process.alive?(pid) end)
  end

  defp reason_code(%{code: code}) when is_atom(code), do: code
  defp reason_code(:max_children), do: :max_children
  defp reason_code(_), do: :start_failed

  defp validate_options(opts) when is_list(opts) do
    if Keyword.keyword?(opts), do: validate_keyword_options(opts), else: invalid_options()
  end

  defp validate_options(_), do: invalid_options()

  defp validate_keyword_options(opts) do
    keys = Keyword.keys(opts)

    if unique_known_keys?(keys) and valid_required_options?(opts) and
         match?({:ok, _}, RoomProfiles.new(Keyword.get(opts, :room_profiles, []))) do
      :ok
    else
      invalid_options()
    end
  end

  defp unique_known_keys?(keys),
    do: length(keys) == length(Enum.uniq(keys)) and Enum.all?(keys, &(&1 in @option_keys))

  defp valid_required_options?(opts) do
    ttl = Keyword.get(opts, :ttl_ms)
    sweep = Keyword.get(opts, :sweep_ms)
    maximum = Keyword.get(opts, :max_sessions)

    not is_nil(Keyword.get(opts, :lab)) and valid_intervals?(ttl, sweep) and
      integer_in?(maximum, 1..1_024)
  end

  defp valid_intervals?(ttl, sweep) when is_integer(ttl) and is_integer(sweep),
    do: ttl in 100..86_400_000 and sweep in 10..ttl

  defp valid_intervals?(_, _), do: false
  defp integer_in?(value, range), do: is_integer(value) and value in range

  defp invalid_options,
    do:
      {:error, Error.new(:invalid_session_config, :session, "session registry options are invalid")}

  defp unknown, do: Error.new(:unknown_session, :session, "session is unknown")

  defp now_ms, do: System.monotonic_time(:millisecond)
end
