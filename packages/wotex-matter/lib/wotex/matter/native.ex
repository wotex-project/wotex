defmodule Wotex.Matter.Native do
  @moduledoc """
  Controls Matter devices with the official Matter SDK.

  The SDK runs in a separate program, `wotex-matter-host`. You build it and supply its absolute
  path and SHA-256. `connect/1` checks the file and starts it; nothing starts earlier, and
  there is no simulator to fall back to.

  With it you can commission a device on the network, read, write, invoke, read events,
  subscribe and open a commissioning window.

  ## The controller's identity

  A controller needs keys and an identity that it keeps in a directory.

  | Option | First time | After that |
  | --- | --- | --- |
  | `storage_mode` | `:create_new` | `:open_existing` |
  | `authority` | `:generate_root` | `:stored` |

  Both need an absolute storage path, the vendor, fabric and node IDs, and the directory with
  the trusted certificates (PAA). Back up the storage: without it, you must commission every
  device again.

  ## Lifecycle

  | `lifecycle` | Behaviour |
  | --- | --- |
  | `:persistent` | One controller runs until you disconnect |
  | `:oneshot` | A controller starts for each read, write or invoke, and stops after it |

  `:oneshot` needs existing storage, and cannot commission, discover or subscribe.

  If several controllers run at the same time, give each its own `listen_port`. Without it, the
  SDK chooses one. Opening a port does not prove that no other program uses it.

  ## Limits and stopping

  At most 64 calls can wait or run. More return `:busy` and are not sent. A call that timed out
  keeps its place until the connection has handled it.

  Stop with `disconnect/1`. This also works when all places are taken. The connection stops as
  well when the process that created it ends. If a request is running, the program is killed
  and you do not know whether the device did it.

  The system must have `/bin/kill`, so that a program that no longer reacts can be stopped.
  """

  @behaviour Wotex.Matter.Client

  alias Wotex.Matter.{Address, Descriptor, Error, Subscription}
  alias Wotex.Matter.Native.{Connection, Executable, Handle, OneshotHandle, Request}

  @type handle :: Handle.t() | OneshotHandle.t()

  @required_options [
    :authority,
    :controller_node_id,
    :executable,
    :executable_sha256,
    :fabric_id,
    :lifecycle,
    :paa_trust_store,
    :storage_mode,
    :storage_path,
    :vendor_id
  ]
  @optional_options [:timeout, :listen_port]
  @allowed_options @optional_options ++ @required_options

  @doc "Starts a persistent native owner or validates passive one-shot options."
  @impl Wotex.Matter.Client
  @spec connect(keyword()) :: {:ok, handle()} | {:error, Error.t()}
  def connect(options) do
    with {:ok, validated} <- validate_options(options) do
      if validated.lifecycle == "oneshot" do
        {:ok, %OneshotHandle{options: options, fabric_id: validated.fabric_id}}
      else
        with {:ok, pid, generation, admission} <- Connection.start(self(), validated) do
          {:ok,
           %Handle{
             pid: pid,
             generation: generation,
             fabric_id: validated.fabric_id,
             admission: admission
           }}
        end
      end
    end
  end

  @doc "Submits one validated native controller request."
  @impl Wotex.Matter.Client
  @spec request(handle(), map(), pos_integer()) ::
          {:ok, term()} | {:error, Error.t()}
  def request(%OneshotHandle{} = handle, %{type: type} = message, timeout)
      when is_integer(timeout) and timeout in 1..60_000 do
    if type in [:read, :write, :invoke] do
      oneshot_request(handle, message, timeout)
    else
      {:error, Error.new(:not_supported)}
    end
  end

  def request(%Handle{} = handle, %{type: type} = message, timeout)
      when is_atom(type) and is_integer(timeout) and timeout in 1..60_000 do
    deadline = System.monotonic_time(:millisecond) + timeout

    cond do
      not is_pid(handle.pid) or not valid_generation?(handle.generation) ->
        {:error, Error.new(:invalid_handle)}

      map_size(message) > 1024 or not Enum.all?(Map.keys(message), &is_atom/1) ->
        {:error, Error.new(:invalid_request)}

      true ->
        with :ok <- Request.validate(message) do
          case request_fabric(message, handle.fabric_id) do
            {:ok, fabric_id} when fabric_id != handle.fabric_id ->
              {:error, Error.new(:fabric_mismatch)}

            {:ok, _} ->
              Connection.request(
                handle.pid,
                handle.generation,
                handle.admission,
                message,
                timeout,
                deadline
              )

            _ ->
              {:error, Error.new(:invalid_request)}
          end
        end
    end
  end

  def request(%Handle{}, _, timeout) when is_integer(timeout) and timeout in 1..60_000,
    do: {:error, Error.new(:invalid_request)}

  def request(_, _, _), do: {:error, Error.new(:invalid_handle)}

  @doc "Establishes one native subscription and binds delivery to the receiver process."
  @impl Wotex.Matter.Client
  @spec subscribe(handle(), map(), pid(), pos_integer()) ::
          {:ok, Subscription.t()} | {:error, Error.t()}
  def subscribe(%OneshotHandle{}, _, _, _), do: {:error, Error.new(:not_supported)}

  def subscribe(handle, request, receiver, timeout),
    do: subscribe_with_credit(handle, request, receiver, timeout, false)

  @doc false
  @spec subscribe_acknowledged(handle(), map(), pid(), pos_integer()) ::
          {:ok, Subscription.t()} | {:error, Error.t()}
  def subscribe_acknowledged(handle, request, receiver, timeout),
    do: subscribe_with_credit(handle, request, receiver, timeout, true)

  defp subscribe_with_credit(%OneshotHandle{}, _, _, _, _),
    do: {:error, Error.new(:not_supported)}

  defp subscribe_with_credit(%Handle{} = handle, request, receiver, timeout, acknowledged)
       when is_map(request) and is_pid(receiver) and is_integer(timeout) and
              timeout in 1..60_000 do
    cond do
      not is_pid(handle.pid) or not valid_generation?(handle.generation) ->
        {:error, Error.new(:invalid_handle)}

      not Process.alive?(receiver) ->
        {:error, Error.new(:receiver_closed)}

      true ->
        with {:ok, request} <- Request.subscription(request, handle.fabric_id) do
          Connection.subscribe(
            handle.pid,
            handle.generation,
            handle.admission,
            request,
            receiver,
            timeout,
            acknowledged
          )
        end
    end
  end

  defp subscribe_with_credit(_, _, _, _, _), do: {:error, Error.new(:invalid_handle)}

  @doc "Cancels one subscription owned by this native controller."
  @impl Wotex.Matter.Client
  @spec unsubscribe(handle(), Subscription.t(), pos_integer()) ::
          :ok | {:error, Error.t()}
  def unsubscribe(%OneshotHandle{}, _, _), do: {:error, Error.new(:not_supported)}

  def unsubscribe(%Handle{} = handle, %Subscription{} = subscription, timeout)
      when is_integer(timeout) and timeout in 1..60_000 do
    if is_pid(handle.pid) and valid_generation?(handle.generation) do
      Connection.unsubscribe(handle.pid, handle.generation, handle.admission, subscription, timeout)
    else
      {:error, Error.new(:invalid_handle)}
    end
  end

  def unsubscribe(_, _, _), do: {:error, Error.new(:invalid_handle)}

  defp request_fabric(%{fabric_id: fabric_id}, _) when is_integer(fabric_id),
    do: {:ok, fabric_id}

  defp request_fabric(%{type: type, paths: paths}, _)
       when type in [:read_paths, :read_events] and is_list(paths) and paths != [] do
    fabrics = Enum.map(paths, fn path -> if is_map(path), do: Map.get(path, :fabric_id) end)

    case Enum.uniq(fabrics) do
      [fabric_id] when is_integer(fabric_id) -> {:ok, fabric_id}
      _ -> :error
    end
  end

  defp request_fabric(%{type: type}, fabric_id)
       when type in [:commission_on_network, :open_window],
       do: {:ok, fabric_id}

  defp request_fabric(_, _), do: :error

  @doc "Performs a real local protocol probe against the owned native controller."
  @spec health(handle(), pos_integer()) :: {:ok, map()} | {:error, Error.t()}
  def health(handle, timeout \\ 1_000)

  def health(%OneshotHandle{}, _), do: {:error, Error.new(:not_supported)}

  def health(%Handle{} = handle, timeout)
      when is_integer(timeout) and timeout in 1..60_000 do
    if is_pid(handle.pid) and valid_generation?(handle.generation) do
      Connection.health(handle.pid, handle.generation, handle.admission, timeout)
    else
      {:error, Error.new(:invalid_handle)}
    end
  end

  def health(_, _), do: {:error, Error.new(:invalid_handle)}

  @doc "Closes the controller. Closing it twice is fine."
  @impl Wotex.Matter.Client
  @spec disconnect(handle()) :: :ok | {:error, Error.t()}
  def disconnect(%Handle{pid: pid, generation: generation, admission: admission})
      when is_pid(pid) and is_binary(generation) do
    Connection.disconnect(pid, generation, admission)
  end

  def disconnect(_), do: :ok

  defp oneshot_request(handle, message, timeout) do
    deadline = System.monotonic_time(:millisecond) + timeout

    with :ok <- Request.validate(message),
         {:ok, validated} <- validate_options(handle.options, deadline),
         :ok <- oneshot_identity(handle, validated),
         :ok <- Address.validate_message(message),
         {:ok, fabric_id} <- request_fabric(message, handle.fabric_id),
         true <- fabric_id == handle.fabric_id,
         :ok <- oneshot_schema(message),
         remaining when remaining > 0 <- deadline - System.monotonic_time(:millisecond),
         {:ok, pid, generation, admission} <-
           Connection.start(self(), %{validated | lifecycle: "persistent", timeout: remaining}) do
      oneshot_operation(pid, generation, admission, message, deadline)
    else
      false -> {:error, Error.new(:fabric_mismatch)}
      remaining when is_integer(remaining) -> {:error, Error.new(:timeout)}
      {:error, %Error{}} = error -> error
    end
  end

  defp oneshot_identity(handle, validated) do
    if validated.lifecycle == "oneshot" and validated.fabric_id == handle.fabric_id,
      do: :ok,
      else: {:error, Error.new(:invalid_handle)}
  end

  defp oneshot_schema(%{type: type} = message) do
    path = Map.take(message, [:fabric_id, :node_id, :endpoint, :cluster, :member])
    kind = if type == :invoke, do: :command, else: :attribute

    result =
      if type == :read,
        do: Descriptor.lookup(kind, path, type),
        else: Descriptor.validate_element(kind, path, type, message.value)

    case result do
      {:ok, _} -> :ok
      error -> error
    end
  end

  defp oneshot_operation(pid, generation, admission, message, deadline) do
    remaining = deadline - System.monotonic_time(:millisecond)

    result =
      if remaining > 0,
        do: Connection.request(pid, generation, admission, message, remaining, deadline),
        else: {:error, Error.new(:timeout)}

    remaining = deadline - System.monotonic_time(:millisecond)

    closed =
      if remaining > 0,
        do: Connection.disconnect(pid, generation, admission, min(remaining, 1_000)),
        else: Connection.invalidate(pid, generation, admission)

    cond do
      not match?({:ok, _}, result) -> result
      System.monotonic_time(:millisecond) > deadline -> oneshot_failure(:timeout, message)
      match?({:error, _}, closed) -> oneshot_close_failure(closed, message)
      true -> result
    end
  after
    Connection.invalidate(pid, generation, admission)
  end

  defp oneshot_failure(code, message) do
    effect = if message.type in [:write, :invoke], do: :unknown, else: :none
    {:error, Error.new(code) |> Error.with_effect(effect)}
  end

  defp oneshot_close_failure({:error, %Error{code: code}}, message),
    do: oneshot_failure(code, message)

  defp validate_options(options, deadline \\ nil)

  defp validate_options(options, deadline) when is_list(options) do
    keys = if Keyword.keyword?(options), do: Keyword.keys(options), else: []

    if keys != [] and length(keys) == length(Enum.uniq(keys)) and
         Enum.sort(keys -- @optional_options) == Enum.sort(@required_options) and
         keys -- @allowed_options == [] do
      validate_values(Map.new(options), deadline)
    else
      {:error, Error.new(:invalid_options)}
    end
  end

  defp validate_options(_, _), do: {:error, Error.new(:invalid_options)}

  defp valid_listen_port?(%{listen_port: port}), do: integer?(port, 1, 65_535)
  defp valid_listen_port?(_), do: true

  defp validate_values(options, outer_deadline) do
    timeout = Map.get(options, :timeout, 5_000)
    mode = {options.storage_mode, options.authority}

    with true <- options.lifecycle in [:persistent, :oneshot],
         true <- mode in [{:create_new, :generate_root}, {:open_existing, :stored}],
         true <- options.lifecycle == :persistent or mode == {:open_existing, :stored},
         true <- integer?(options.vendor_id, 1, 65_534),
         true <- integer?(options.fabric_id, 1, 0xFFFFFFFFFFFFFFFF),
         true <- integer?(options.controller_node_id, 1, 0xFFFFFFEFFFFFFFFF),
         true <- valid_listen_port?(options),
         true <- integer?(timeout, 1, 60_000),
         deadline <- executable_deadline(timeout, outer_deadline),
         :ok <- absolute_path(options.storage_path),
         :ok <- absolute_path(options.paa_trust_store),
         {:ok, executable} <-
           Executable.verify(options.executable, options.executable_sha256, deadline),
         :ok <- trust_directory(options.paa_trust_store),
         remaining when remaining > 0 <- deadline - System.monotonic_time(:millisecond) do
      {:ok,
       options
       |> Map.put(:executable, executable.path)
       |> Map.put(:timeout, remaining)
       |> Map.update!(:lifecycle, &Atom.to_string/1)
       |> Map.update!(:storage_mode, &Atom.to_string/1)
       |> Map.update!(:authority, &Atom.to_string/1)}
    else
      {:error, %Error{}} = error -> error
      remaining when is_integer(remaining) -> {:error, Error.new(:timeout, :executable)}
      _ -> {:error, Error.new(:invalid_options)}
    end
  end

  defp executable_deadline(timeout, outer_deadline) do
    deadline = System.monotonic_time(:millisecond) + timeout
    if is_integer(outer_deadline), do: min(deadline, outer_deadline), else: deadline
  end

  defp trust_directory(path) do
    case File.lstat(path) do
      {:ok, %{type: :directory}} -> :ok
      _ -> :error
    end
  end

  defp absolute_path(path) when is_binary(path) do
    if Path.type(path) == :absolute and byte_size(path) <= 4_096 and
         not String.contains?(path, <<0>>),
       do: :ok,
       else: :error
  end

  defp absolute_path(_), do: :error

  defp integer?(value, minimum, maximum),
    do: is_integer(value) and value >= minimum and value <= maximum

  defp valid_generation?(generation),
    do: is_binary(generation) and Regex.match?(~r/\A[0-9a-f]{32}\z/, generation)
end
