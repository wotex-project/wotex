defmodule InstalledStore do
  @moduledoc false

  @behaviour Wotex.Runtime.Transport
  @behaviour Wotex.Runtime.Credentials

  use GenServer, restart: :temporary

  alias Wotex.Runtime.{BindingProfile, ConsumedThing, Context, Result}
  alias Wotex.Runtime.Implementation.{Admission, Error}

  @href "local://readings/temperature"
  @record_href "local://readings/record"
  @canary "consumer-only-canary"

  @spec start_link({Path.t(), pid()}) :: GenServer.on_start()
  def start_link(options), do: GenServer.start_link(__MODULE__, options)

  @spec thing(
          pid(),
          Wotex.Runtime.Implementation.Plan.t(),
          (-> Wotex.Runtime.Implementation.Inputs.t())
        ) :: ConsumedThing.t()
  def thing(pid, plan, current) do
    {:ok, td} =
      Wotex.ThingDescription.from_map(%{
        "@context" => Wotex.td_context_1_1(),
        "title" => "Local readings",
        "securityDefinitions" => %{"open" => %{"scheme" => "nosec"}},
        "security" => ["open"],
        "actions" => %{
          "record" => %{
            "input" => %{"type" => "integer", "minimum" => -100, "maximum" => 100},
            "forms" => [
              %{
                "href" => @record_href,
                "op" => ["invokeaction"],
                "contentType" => "application/json"
              }
            ]
          }
        },
        "properties" => %{
          "temperature" => %{
            "type" => "integer",
            "forms" => [
              %{
                "href" => @href,
                "op" => ["readproperty", "writeproperty"],
                "contentType" => "application/json"
              }
            ]
          }
        }
      })

    {:ok, profile} =
      BindingProfile.new(
        id: :local,
        schemes: ["local"],
        operations: [:readproperty, :writeproperty, :invokeaction],
        media_types: ["application/json"]
      )

    config = %{pid: pid, key: plan.instance_key, current: current}

    {:ok, thing} =
      ConsumedThing.new(td,
        profiles: [profile],
        credentials: {__MODULE__, @canary},
        transports: %{local: {__MODULE__, config}}
      )

    thing
  end

  @impl Wotex.Runtime.Credentials
  def resolve(_, _, _, @canary), do: {:ok, @canary}

  @impl Wotex.Runtime.Transport
  def request(
        %{resolved_href: @href, operation: :readproperty, affordance_name: "temperature"} = request,
        %{credential: @canary},
        config
      ) do
    false = inspect(request) =~ @canary
    remaining = Context.remaining_ms(request.deadline, System.monotonic_time(:millisecond))

    with true <- is_integer(remaining) and remaining > 0,
         {:ok, value} <-
           GenServer.call(
             config.pid,
             {:read, config.key, config.current.(), request.deadline},
             remaining
           ) do
      Result.new(request.request_id, request.operation, value)
    else
      _ -> {:error, :unavailable}
    end
  end

  def request(
        %{
          resolved_href: href,
          operation: operation,
          affordance_name: name,
          input: value
        } = request,
        %{credential: @canary},
        config
      )
      when is_integer(value) and value in -100..100 and
             ((href == @href and operation == :writeproperty and name == "temperature") or
                (href == @record_href and operation == :invokeaction and name == "record")) do
    false = inspect(request) =~ @canary
    remaining = Context.remaining_ms(request.deadline, System.monotonic_time(:millisecond))
    inputs = config.current.()

    if is_integer(remaining) and remaining > 0 do
      write = {:append, config.key, inputs, request.deadline, request.request_id, operation, value}

      try do
        GenServer.call(config.pid, write, remaining)
      catch
        :exit, _ -> {:error, Error.new(:effect_unknown, :request, %{instance_key: config.key})}
      end
    else
      {:error, :expired}
    end
  end

  def request(_, _, _), do: {:error, :unsupported}
  @impl Wotex.Runtime.Transport
  def subscribe(_, _, _, _), do: {:error, :unsupported}
  @impl Wotex.Runtime.Transport
  def unsubscribe(_, _, _, _), do: {:error, :unsupported}

  @impl GenServer
  def init({path, owner}), do: {:ok, %{path: path, lock: path <> ".lock", owner: owner, plan: nil}}

  @impl GenServer
  def handle_call({:open, plan, inputs}, _, %{plan: nil} = state) do
    with :ok <- authorize(plan, inputs),
         :ok <- acquire(state, plan.admission.descriptor.value["state"]["format"]) do
      {:reply, :ok, %{state | plan: plan}}
    else
      {:error, %Error{code: code}} -> {:reply, {:error, code}, state}
      error -> {:reply, error, state}
    end
  end

  def handle_call({:read, key, inputs, deadline}, _, %{plan: %{instance_key: key} = plan} = state) do
    result =
      with :ok <- authorize(plan, inputs),
           true <- System.monotonic_time(:millisecond) < deadline,
           {:ok, <<"local.store.1\n", value::binary>>} <- File.read(state.path),
           last <- List.last(String.split(value, "\n")),
           {integer, ""} <- Integer.parse(last) do
        {:ok, integer}
      else
        _ -> {:error, :denied}
      end

    {:reply, result, state}
  end

  def handle_call(
        {:append, key, inputs, deadline, id, operation, value},
        _,
        %{plan: %{instance_key: key} = plan} = state
      ) do
    with :ok <- authorize(plan, inputs),
         true <- System.monotonic_time(:millisecond) < deadline do
      # Hold the reply so the test can kill the owner after a real local append.
      File.write!(state.path, "\n#{value}", [:append, :sync])
      send(state.owner, {:appended, self(), id, operation})
      {:noreply, state}
    else
      _ -> {:reply, {:error, :denied}, state}
    end
  end

  def handle_call({:close, key}, _, %{plan: %{instance_key: key}} = state) do
    :ok = File.rm(state.lock)
    {:stop, :normal, :released, state}
  end

  def handle_call(_, _, state), do: {:reply, {:error, :stale_generation}, state}

  defp authorize(plan, inputs) do
    grant = %{"kind" => "store", "resource" => "local.readings", "operations" => ["read", "write"]}

    with :ok <- Admission.revalidate(plan.admission, inputs) do
      if plan.admission.value["permissions"] == [grant], do: :ok, else: {:error, :permission_denied}
    end
  end

  # A marker acquired by exclusive create remains after forced owner death.
  # The consumer must reconcile it before any future open.
  defp acquire(state, format) do
    case File.open(state.lock, [:write, :exclusive]) do
      {:ok, handle} ->
        :ok = File.close(handle)

        case File.read(state.path) do
          {:ok, <<"local.store.1\n", _::binary>>} when format == "local.store.1" ->
            :ok

          _ ->
            :ok = File.rm(state.lock)
            {:error, :state_incompatible}
        end

      {:error, :eexist} ->
        {:error, :cleanup_unconfirmed}

      {:error, _} ->
        {:error, :startup_failed}
    end
  end
end
