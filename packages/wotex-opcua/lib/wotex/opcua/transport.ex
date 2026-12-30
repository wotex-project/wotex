defmodule Wotex.OPCUA.Transport do
  @moduledoc """
  Connects `Wotex.Runtime` to OPC UA.

  Give it to a ConsumedThing with the options of the client. The settings must name the server (`:target`), and it must be the
  one in the Form.

  | Request | Result |
  | --- | --- |
  | Read | The value, with its status and times |
  | Write | `nil`, with the status |
  | Observe | A new value each time, until you stop |
  | Invoke an Action | Ordered Method arguments and named outputs with `:interactions` |
  | Subscribe to an Event | Selected BaseEventType fields with `:interactions` |

  A read or write opens a session and closes it again. Observing keeps its own session open in a `Wotex.OPCUA.RuntimeRelay`.
  With `:subscription` you set the interval, queue, keepalive and lifetime. `:max_queue_length` is the number of messages that
  may wait in your process: 1 to 10,000, default 1,000.

  Passwords belong in the options of the client; passing one with a request is an error. Errors have a class, so that the
  Runtime knows whether trying again can help.
  """
  @behaviour Wotex.Runtime.Transport
  alias Wotex.OPCUA
  alias Wotex.OPCUA.{Address, Error, Events, Interactions, Mapping, RuntimeRelay, Value}
  alias Wotex.Runtime.{Context, ExecutionContext, Request, Result}

  @impl Wotex.Runtime.Transport
  def request(request, execution, config),
    do: classified(run_request(request, execution, config))

  @impl Wotex.Runtime.Transport
  def subscribe(request, owner, execution, config),
    do: classified(run_subscribe(request, owner, execution, config))

  @impl Wotex.Runtime.Transport
  def unsubscribe(handle, request, execution, config),
    do: classified(run_unsubscribe(handle, request, execution, config))

  @impl Wotex.Runtime.Transport
  def decode_frame(frame, request, config), do: classified(run_decode_frame(frame, request, config))

  defp classified({:error, %Error{} = error}), do: {:error, Error.classify(error)}
  defp classified(result), do: result

  defp run_request(
         %Request{operation: :invokeaction} = request,
         %ExecutionContext{credential: nil},
         config
       )
       when is_list(config) do
    with {:ok, route, options, deadline} <- interaction(request, config),
         {:ok, arguments} <- Interactions.input(route.inputs, request.input) do
      OPCUA.with_connection(options, fn session ->
        with :ok <- Interactions.verify(session, route),
             {:ok, timeout} <- budget(deadline, 5000),
             message = %{
               type: :call,
               node_id: route.node,
               value: %{object_id: route.object_id, arguments: arguments}
             },
             {:ok, reply} <- OPCUA.send(%{session | timeout: timeout}, message),
             {:ok, payload, metadata} <- Interactions.output(route, reply) do
          Result.new(request.request_id, :invokeaction, payload, metadata: metadata)
        end
      end)
    end
  end

  defp run_request(%Request{operation: operation}, %ExecutionContext{credential: nil}, _)
       when operation not in [:readproperty, :writeproperty],
       do: {:error, Error.new(:unsupported_operation)}

  defp run_request(%Request{} = request, %ExecutionContext{credential: nil}, config)
       when is_list(config) do
    with true <- Keyword.keyword?(config),
         {:ok, mapping} <-
           Mapping.command(request.form, request.operation, request.input, request.resolved_href),
         true <- Keyword.get(config, :target) == mapping.target,
         {:ok, timeout} <- budget(request.deadline, Keyword.get(config, :timeout, 5000)) do
      deadline = System.monotonic_time(:millisecond) + timeout

      options =
        config
        |> Keyword.drop([:target, :subscription, :max_queue_length])
        |> Keyword.put(:timeout, timeout)

      OPCUA.with_connection(options, fn session ->
        remaining = deadline - System.monotonic_time(:millisecond)
        execute(session, mapping.message, request, remaining)
      end)
    else
      {:error, %Error{}} = error -> error
      _ -> {:error, Error.new(:target_mismatch)}
    end
  end

  defp run_request(_, _, _), do: {:error, Error.new(:invalid_transport_context)}

  @stream_parameters [
    :publishing_interval_ms,
    :sampling_interval_ms,
    :queue_size,
    :discard_oldest,
    :keepalive_count,
    :lifetime_count
  ]
  @observation_metadata %{
    "sequence" => :sequence,
    "publish_time" => :publish_time,
    "client_handle" => :client_handle,
    "overflow" => :overflow,
    "datetime_resolution_ns" => :datetime_resolution_ns,
    "raw_datetime_ticks_available" => :raw_datetime_ticks_available
  }

  defp interaction(request, config) do
    with true <-
           Keyword.keyword?(config) and
             length(config) == length(Keyword.keys(config) |> Enum.uniq()),
         {:ok, route} <- Interactions.route(config[:interactions], request),
         :ok <- target(config, route),
         true <- config[:endpoint] === route.target and config[:security_mode] == :sign_and_encrypt,
         true <-
           config[:security_policy] in [
             :basic256sha256,
             :aes128_sha256_rsaoaep,
             :aes256_sha256_rsapss
           ],
         true <- Keyword.get(config, :lifecycle, :persistent) == :persistent,
         {:ok, timeout} <- budget(request.deadline, Keyword.get(config, :timeout, 5000)) do
      options =
        config
        |> Keyword.drop([:interactions, :target, :max_queue_length])
        |> Keyword.put(:timeout, min(timeout, 5000))

      {:ok, route, options, System.monotonic_time(:millisecond) + options[:timeout]}
    else
      false -> {:error, Error.new(:invalid_transport_context)}
      error -> error
    end
  end

  defp run_subscribe(
         %Request{operation: :subscribeevent, input: nil} = request,
         owner,
         %ExecutionContext{credential: nil},
         config
       )
       when is_list(config) and is_pid(owner) and node(owner) == node() do
    with {:ok, route, options, deadline} <- interaction(request, config),
         {:ok, max_queue} <- max_queue_length(Keyword.get(config, :max_queue_length, 16)),
         true <- Process.alive?(owner) do
      RuntimeRelay.open(%{
        owner: owner,
        node_id: Address.to_string(route.node),
        event: route,
        parameters: %{
          publishing_interval_ms: 500,
          sampling_interval_ms: 0,
          queue_size: 16,
          discard_oldest: true,
          keepalive_count: 10,
          lifetime_count: 30,
          capability: "events@1"
        },
        connection: options,
        max_queue_length: min(max_queue, 16),
        deadline: deadline
      })
    else
      false -> {:error, Error.new(:invalid_transport_context)}
      error -> error
    end
  end

  defp run_subscribe(%Request{operation: :subscribeevent}, _, _, _),
    do: {:error, Error.new(:unsupported_operation)}

  defp run_subscribe(
         %Request{operation: :observeproperty, input: nil} = request,
         owner,
         %ExecutionContext{credential: nil},
         config
       )
       when is_pid(owner) and node(owner) == node() and is_list(config) do
    with true <- Keyword.keyword?(config) and Process.alive?(owner),
         {:ok, mapping} <-
           Mapping.command(request.form, request.operation, nil, request.resolved_href),
         :ok <- target(config, mapping),
         {:ok, parameters} <- stream_parameters(Keyword.get(config, :subscription, %{})),
         {:ok, max_queue_length} <- max_queue_length(Keyword.get(config, :max_queue_length, 1000)),
         {:ok, timeout} <- budget(request.deadline, Keyword.get(config, :timeout, 5000)) do
      RuntimeRelay.open(%{
        owner: owner,
        node_id: Address.to_string(mapping.message.node_id),
        parameters: parameters,
        max_queue_length: max_queue_length,
        connection: Keyword.drop(config, [:target, :subscription, :max_queue_length]),
        deadline: System.monotonic_time(:millisecond) + timeout
      })
    else
      {:error, %Error{}} = error -> error
      _ -> {:error, Error.new(:invalid_transport_context)}
    end
  end

  defp run_subscribe(_, _, _, _), do: {:error, Error.new(:invalid_transport_context)}

  defp run_unsubscribe(
         handle,
         %Request{operation: :unsubscribeevent} = request,
         %ExecutionContext{credential: nil},
         config
       )
       when is_list(config) do
    with {:ok, route} <- Interactions.route(config[:interactions], request),
         :ok <- target(config, route) do
      RuntimeRelay.close(handle, route)
    end
  end

  defp run_unsubscribe(handle, _, %ExecutionContext{credential: nil}, _),
    do: RuntimeRelay.close(handle)

  defp run_unsubscribe(handle, _, _, _) do
    with :ok <- RuntimeRelay.close(handle), do: {:error, Error.new(:invalid_transport_context)}
  end

  defp run_decode_frame(
         {:event, value, metadata},
         %Request{operation: :subscribeevent} = request,
         config
       )
       when is_list(config) do
    with {:ok, route} <- Interactions.route(config[:interactions], request),
         do: Events.project(value, metadata, route.namespaces)
  end

  defp run_decode_frame({:value, value, metadata}, %Request{operation: :observeproperty}, _) do
    with {:ok, observed} <- observation_metadata(metadata),
         {:ok, payload, projected} <- Value.native_result(value),
         do: {:ok, payload, Map.merge(projected, observed)}
  end

  defp run_decode_frame({:error, %Error{} = error}, _, _), do: {:error, error}
  defp run_decode_frame(_, _, _), do: :ignore

  defp target(config, mapping) do
    if Keyword.get(config, :target) == mapping.target,
      do: :ok,
      else: {:error, Error.new(:target_mismatch)}
  end

  defp stream_parameters(parameters) when is_map(parameters) do
    if Enum.all?(Map.keys(parameters), &(&1 in @stream_parameters)),
      do: {:ok, parameters},
      else: {:error, Error.new(:invalid_value)}
  end

  defp stream_parameters(_), do: {:error, Error.new(:invalid_value)}

  defp max_queue_length(value) when is_integer(value) and value in 1..10_000, do: {:ok, value}
  defp max_queue_length(_), do: {:error, Error.new(:invalid_value)}

  defp observation_metadata(metadata) when is_map(metadata) and map_size(metadata) == 6 do
    Enum.reduce_while(metadata, {:ok, %{}}, fn {key, value}, {:ok, observed} ->
      case Map.fetch(@observation_metadata, key) do
        {:ok, atom} -> {:cont, {:ok, Map.put(observed, atom, value)}}
        :error -> {:halt, {:error, Error.new(:invalid_native_frame)}}
      end
    end)
  end

  defp observation_metadata(_), do: {:error, Error.new(:invalid_native_frame)}

  defp execute(session, message, request, remaining) when remaining > 0 do
    with {:ok, message} <- native_message(session, message),
         {:ok, value} <- OPCUA.send(%{session | timeout: remaining}, message),
         {:ok, payload, metadata} <- project(value),
         do: Result.new(request.request_id, request.operation, payload, metadata: metadata)
  end

  defp execute(_, _, _, _), do: {:error, Error.new(:deadline_exceeded)}

  # Persistent native results are typed DataValues or individual Write statuses;
  # one-shot results keep their versioned compatibility shapes.
  defp project(%{"has_value" => _} = data_value), do: Value.native_result(data_value)

  defp project(%{"status" => status} = result)
       when map_size(result) == 1 and is_integer(status) and status in 0..0x7FFFFFFF,
       do: {:ok, nil, %{status: status}}

  defp project(value), do: Value.result(value)

  defp native_message(
         %OPCUA.Session{client: Wotex.OPCUA.Open62541},
         %{type: :write, value: %{type: "ByteString", array: true, value: encoded}} = message
       )
       when is_list(encoded) do
    result =
      Enum.reduce_while(encoded, {:ok, []}, fn item, {:ok, bytes} ->
        case decode_byte(item) do
          {:ok, value} -> {:cont, {:ok, [value | bytes]}}
          error -> {:halt, error}
        end
      end)

    case result do
      {:ok, bytes} -> {:ok, put_in(message.value.value, Enum.reverse(bytes))}
      error -> error
    end
  end

  defp native_message(
         %OPCUA.Session{client: Wotex.OPCUA.Open62541},
         %{type: :write, value: %{type: "ByteString", value: encoded}} = message
       )
       when is_binary(encoded) do
    case decode_byte(encoded) do
      {:ok, bytes} -> {:ok, put_in(message.value.value, bytes)}
      error -> error
    end
  end

  defp native_message(_, message), do: {:ok, message}

  defp decode_byte(nil), do: {:ok, nil}

  defp decode_byte(encoded) when is_binary(encoded) do
    case Base.decode64(encoded) do
      {:ok, bytes} -> {:ok, bytes}
      :error -> {:error, Error.new(:invalid_bytestring)}
    end
  end

  defp budget(deadline, max) when is_integer(max) and max in 1..60_000 do
    now =
      if is_struct(deadline, DateTime),
        do: DateTime.utc_now(),
        else: System.monotonic_time(:millisecond)

    case Context.remaining_ms(deadline, now) do
      :infinity -> {:ok, max}
      left when is_integer(left) and left > 0 -> {:ok, min(left, max)}
      _ -> {:error, Error.new(:deadline_exceeded)}
    end
  end

  defp budget(_, _), do: {:error, Error.new(:invalid_timeout)}
end
