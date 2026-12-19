defmodule InstalledNotifications do
  @moduledoc false

  @behaviour Wotex.Runtime.Transport
  @behaviour Wotex.Runtime.Credentials
  @behaviour :gen_event

  alias Wotex.Runtime.{BindingProfile, ConsumedThing}
  alias Wotex.Runtime.Implementation.{Admission, Lifecycle}

  @href "local://readings/temperature"
  @service %{
    "kind" => "service",
    "resource" => "local.readings",
    "operations" => ["listen", "release"]
  }

  @spec thing(
          pid(),
          Wotex.Runtime.Implementation.Plan.t(),
          (-> Wotex.Runtime.Implementation.Inputs.t()),
          (-> :ok)
        ) ::
          ConsumedThing.t()
  def thing(manager, plan, current, handoff) do
    {:ok, td} =
      Wotex.ThingDescription.from_map(%{
        "@context" => Wotex.td_context_1_1(),
        "title" => "Local observations",
        "securityDefinitions" => %{"open" => %{"scheme" => "nosec"}},
        "security" => ["open"],
        "properties" => %{
          "temperature" => %{
            "type" => "integer",
            "observable" => true,
            "forms" => [
              %{
                "href" => @href,
                "op" => ["observeproperty", "unobserveproperty"],
                "contentType" => "application/octet-stream"
              }
            ]
          }
        }
      })

    {:ok, profile} =
      BindingProfile.new(
        id: :local,
        schemes: ["local"],
        operations: [:observeproperty, :unobserveproperty],
        media_types: ["application/octet-stream"]
      )

    config = %{manager: manager, plan: plan, current: current, observer: self(), handoff: handoff}

    {:ok, thing} =
      ConsumedThing.new(td,
        profiles: [profile],
        credentials: {__MODULE__, self()},
        transports: %{local: {__MODULE__, config}}
      )

    thing
  end

  @impl Wotex.Runtime.Credentials
  def resolve(_, _, context, observer) do
    ref = make_ref()
    send(observer, {:resolved, context.request_id, ref})
    {:ok, ref}
  end

  @impl Wotex.Runtime.Transport
  def request(_, _, _), do: {:error, :unsupported}

  @impl Wotex.Runtime.Transport
  def subscribe(
        %{resolved_href: @href, operation: :observeproperty, deadline: deadline},
        owner,
        %{credential: ref},
        config
      )
      when is_reference(ref) do
    handle = {__MODULE__, make_ref()}
    key = config.plan.instance_key

    state =
      Map.merge(Map.delete(config, :handoff), %{
        handle: handle,
        owner: owner,
        key: key,
        deadline: deadline
      })

    with :ok <- :gen_event.add_handler(config.manager, handle, state) do
      :ok = config.handoff.()
      {:ok, {handle, key, owner}}
    end
  end

  def subscribe(_, _, _, _), do: {:error, :unsupported}

  @impl Wotex.Runtime.Transport
  def unsubscribe(
        {handle, key, owner},
        %{resolved_href: @href, operation: :unobserveproperty},
        _,
        %{manager: manager, plan: %{instance_key: key}}
      )
      when owner == self() do
    :gen_event.call(manager, handle, {:release, key, owner})
  end

  def unsubscribe(_, _, _, _), do: {:error, :foreign_handle}

  @impl Wotex.Runtime.Transport
  def decode_frame({handle, key, seq}, _, %{manager: manager, plan: %{instance_key: key}} = config) do
    # The manager retains one frame until this owner takes it. A drain can
    # retire the pending frame while the subscription process is suspended.
    case :gen_event.call(manager, handle, {:take, key, self(), seq}) do
      {:ok, <<value::signed-16>>} ->
        send(config.observer, {:decoded, key, seq})
        {:ok, value, %{generation: key.generation, sequence: seq}}

      _ ->
        :ignore
    end
  end

  def decode_frame(_, _, _), do: :ignore

  @impl :gen_event
  def init(state) do
    if live?(state) do
      {:ok, admitted} = Lifecycle.new(state.plan)
      starting = step(admitted, :start)
      monitor = Process.monitor(state.owner)
      ready = step(starting, :ready)
      send(state.observer, {:opened, state.owner, state.key, state.handle})
      {:ok, Map.merge(state, %{monitor: monitor, next: 1, pending: nil, lifecycle: ready})}
    else
      {:error, :unavailable}
    end
  end

  @impl :gen_event
  def handle_call({:release, key, owner}, %{key: key, owner: owner}) do
    {:remove_handler, :ok}
  end

  def handle_call({:drain, key}, %{key: key, lifecycle: %{state: :ready}} = state), do: lost(state)

  def handle_call(
        {:report, key, seq, <<_::16>> = bytes},
        %{key: key, lifecycle: %{state: :ready}} = state
      )
      when seq in 1..65_535 do
    cond do
      not live?(state) ->
        lost(state)

      seq < state.next ->
        {:ok, :duplicate, state}

      state.pending != nil ->
        {:ok, :overloaded, state}

      seq != state.next ->
        lost(state)

      true ->
        send(state.owner, {:wotex_transport_frame, {state.handle, key, seq}})
        {:ok, :accepted, %{state | pending: {seq, bytes}, next: seq + 1}}
    end
  end

  def handle_call(
        {:take, key, owner, seq},
        %{key: key, owner: owner, pending: {seq, bytes}} = state
      ) do
    if live?(state), do: {:ok, {:ok, bytes}, %{state | pending: nil}}, else: lost(state)
  end

  def handle_call(_, state), do: {:ok, :ignored, state}

  @impl :gen_event
  def handle_info({:DOWN, ref, :process, owner, _}, %{monitor: ref, owner: owner}),
    do: :remove_handler

  def handle_info(_, state), do: {:ok, state}

  @impl :gen_event
  def handle_event(_, state), do: {:ok, state}

  @impl :gen_event
  def terminate(_, state) do
    Process.demonitor(state.monitor, [:flush])

    lifecycle =
      cond do
        not Process.alive?(state.owner) -> step(state.lifecycle, :owner_lost, :owner_lost, :pending)
        state.lifecycle.state == :ready -> step(state.lifecycle, :drain)
        true -> state.lifecycle
      end

    send(state.observer, {:released, state.owner, state.handle, lifecycle})
    :ok
  end

  defp live?(state) do
    state.plan.admission.value["permissions"] == [@service] and
      Admission.revalidate(state.plan.admission, state.current.()) == :ok and
      System.monotonic_time(:millisecond) < state.deadline and Process.alive?(state.owner)
  end

  defp lost(state) do
    send(state.owner, {:wotex_transport_status, :session_lost})

    {:ok, :session_lost,
     %{state | lifecycle: step(state.lifecycle, :drain, :session_lost), pending: nil}}
  end

  defp step(lifecycle, type, reason \\ nil, outcome \\ nil) do
    event = %{
      instance_key: lifecycle.instance_key,
      type: type,
      reason: reason,
      cleanup_outcome: outcome
    }

    {:ok, next} = Lifecycle.transition(lifecycle, event)
    next
  end
end
