defmodule Wotex.CoAP.Native.Options do
  @moduledoc """
  Checks what callers pass to `Wotex.CoAP.Native.Connection`.

  You do not call this yourself. It covers the settings of a connection, the fields of a
  request and the options of an observation. Nothing is sent and no program is started.
  `config/1` does read the files of the OSCORE program, to compare them with the build.

  An unknown or repeated option is an error.
  """

  alias Wotex.CoAP.{Error, NativeBackend, Security}
  alias Wotex.CoAP.Native.Command

  @keys [:host, :port, :timeout, :owner, :security, :native_backend]
  @maximum_body_bytes 1_048_576
  @maximum_body_chunk_bytes 32_768
  @mutating_methods [:post, :put, :delete]
  @observation_defaults %{
    renew: true,
    confirmable: true,
    observation_kind: :property,
    max_queue_length: 1000,
    accept: nil
  }

  @typedoc "Validated startup values for one native generation."
  @type config :: %{
          host: String.t(),
          port: 1..65_535,
          timeout: 1..60_000,
          owner: pid(),
          security: Security.t(),
          native_backend: NativeBackend.t()
        }

  @typedoc "Checked options of an observation."
  @type observation :: %{
          parameters: map(),
          receiver: pid(),
          max_queue_length: 1..10_000
        }

  @typedoc "The largest answer that a caller accepts, in bytes."
  @type body_limit :: 32_768..1_048_576

  @doc "Checks the settings of a connection. Starts nothing."
  @spec config(term()) :: {:ok, config()} | {:error, Error.t()}
  def config(options) do
    with {:ok, values} <- options(options, %{}),
         :ok <- host(Map.get(values, :host)),
         :ok <- port(Map.get(values, :port, 5683)),
         :ok <- timeout(Map.get(values, :timeout, 5_000)),
         :ok <- owner(Map.get(values, :owner, self())),
         :ok <- oscore(Map.get(values, :security)),
         {:ok, backend} <- NativeBackend.verify(Map.get(values, :native_backend)) do
      {:ok,
       %{
         host: values.host,
         port: Map.get(values, :port, 5683),
         timeout: Map.get(values, :timeout, 5_000),
         owner: Map.get(values, :owner, self()),
         security: values.security,
         native_backend: backend
       }}
    end
  end

  @doc "Checks a request by encoding it, before it is queued."
  @spec valid_request(map(), pos_integer(), pos_integer()) :: :ok | {:error, Error.t()}
  def valid_request(parameters, generation, timeout) do
    with {:ok, request} <- request_parameters(parameters, "body"),
         {:ok, command} <- Command.new(generation),
         {:ok, _, _, _} <- Command.encode(command, :request, request, timeout),
         do: :ok,
         else: (_ -> failure(:invalid_request))
  end

  @doc "Returns the request to send. A payload is replaced by `body_id`, because it is sent first."
  @spec request_parameters(map(), String.t()) :: {:ok, map()} | :error
  def request_parameters(parameters, body_id) do
    allowed = [:method, :path, :confirmable, :accept, :content_format, :payload]

    with true <- Map.keys(parameters) -- allowed == [],
         :ok <- valid_payload(parameters) do
      request = Map.delete(parameters, :payload)

      if Map.has_key?(parameters, :payload),
        do: {:ok, Map.put(request, :body_id, body_id)},
        else: {:ok, request}
    else
      _ -> :error
    end
  end

  defp valid_payload(parameters) do
    case Map.fetch(parameters, :payload) do
      :error -> :ok
      {:ok, payload} when is_binary(payload) and byte_size(payload) <= @maximum_body_bytes -> :ok
      _ -> :error
    end
  end

  @doc "Checks the options of an observation and adds the defaults."
  @spec observation(binary(), term(), term()) :: {:ok, observation()} | {:error, Error.t()}
  def observation(path, receiver, options) do
    with {:ok, values} <- observation_values(options, %{}),
         values = Map.merge(@observation_defaults, values),
         true <- is_pid(receiver) and node(receiver) == node() and Process.alive?(receiver),
         {:ok, _} <- Wotex.CoAP.message(%{method: :get, path: path}),
         true <- is_boolean(values.renew) and is_boolean(values.confirmable),
         true <- values.observation_kind in [:property, :event],
         true <- is_integer(values.max_queue_length) and values.max_queue_length in 1..10_000,
         {:ok, accept} <- accept(values.accept) do
      parameters =
        values
        |> Map.take([:confirmable, :observation_kind, :renew])
        |> Map.put(:path, path)
        |> Map.merge(accept)

      {:ok,
       %{parameters: parameters, receiver: receiver, max_queue_length: values.max_queue_length}}
    else
      _ -> failure(:invalid_observation_options)
    end
  end

  defp accept(nil), do: {:ok, %{}}
  defp accept(value) when is_integer(value) and value in 0..65_535, do: {:ok, %{accept: value}}
  defp accept(_), do: :error

  defp observation_values([], values), do: {:ok, values}

  defp observation_values([{key, value} | rest], values)
       when is_map_key(@observation_defaults, key) and not is_map_key(values, key),
       do: observation_values(rest, Map.put(values, key, value))

  defp observation_values(_, _), do: failure(:invalid_observation_options)

  @doc "Says whether a request can change something on the device."
  @spec mutating?(term()) :: boolean()
  def mutating?(%{method: method}), do: method in @mutating_methods
  def mutating?(_), do: false

  @doc "Returns the largest answer that the caller accepts, in bytes."
  @spec request_options(term()) :: {:ok, body_limit()} | {:error, Error.t()}
  def request_options([]), do: {:ok, @maximum_body_bytes}

  def request_options([{:max_body_size, value}])
      when is_integer(value) and value in @maximum_body_chunk_bytes..@maximum_body_bytes,
      do: {:ok, value}

  def request_options(_), do: failure(:invalid_request)

  @doc "Splits a queued call into the request and its answer limit."
  @spec bounded_call(term()) :: {:ok, map(), body_limit()} | :error
  def bounded_call({parameters, maximum_body_bytes})
      when is_map(parameters) and is_integer(maximum_body_bytes) and
             maximum_body_bytes in @maximum_body_chunk_bytes..@maximum_body_bytes,
      do: {:ok, parameters, maximum_body_bytes}

  def bounded_call(parameters) when is_map(parameters),
    do: {:ok, parameters, @maximum_body_bytes}

  def bounded_call(_), do: :error

  defp options([], values), do: {:ok, values}

  defp options([{key, value} | rest], values)
       when key in @keys and not is_map_key(values, key),
       do: options(rest, Map.put(values, key, value))

  defp options(_, _), do: failure(:invalid_options)

  defp host(value) when is_binary(value) and byte_size(value) in 1..45 do
    if String.valid?(value) and :binary.match(value, <<0>>) == :nomatch do
      case :inet.parse_address(String.to_charlist(value)) do
        {:ok, _} -> :ok
        _ -> failure(:invalid_host)
      end
    else
      failure(:invalid_host)
    end
  end

  defp host(_), do: failure(:invalid_host)

  defp port(value) when is_integer(value) and value in 1..65_535, do: :ok
  defp port(_), do: failure(:invalid_port)

  defp timeout(value) when is_integer(value) and value in 1..60_000, do: :ok
  defp timeout(_), do: failure(:invalid_timeout)

  defp owner(value) when is_pid(value) and node(value) == node() do
    if Process.alive?(value), do: :ok, else: failure(:invalid_owner)
  end

  defp owner(_), do: failure(:invalid_owner)

  defp oscore(%Security{mode: :oscore} = security), do: Security.validate(security)
  defp oscore(_), do: failure(:unsupported_security)

  defp failure(code), do: {:error, Error.new(code)}
end
