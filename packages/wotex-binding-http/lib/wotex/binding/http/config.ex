defmodule Wotex.Binding.HTTP.Config do
  @moduledoc """
  The settings of the HTTP transport: your client, extra headers and limits.

  | Option | Meaning | Default |
  | --- | --- | ---: |
  | `client` | `{module, config}` with your `Wotex.Binding.HTTP.Client`. Required | |
  | `headers` | Headers for every request, without passwords | `[]` |
  | `max_request_bytes` | The JSON that you send | 1,048,576 |
  | `max_response_bytes` | A complete answer | 4,194,304 |
  | `max_event_bytes` | The data of one event | 1,048,576 |
  | `max_header_count` | The number of headers | 64 |
  | `max_header_bytes` | All names and values together | 65,536 |
  | `max_uri_bytes` | The address | 8,192 |

  Do not put a password in the client configuration. It is not checked, and it stays in memory. Passwords come with
  each request.

  > #### Create it once {: .warning}
  >
  > Keep the result of `new/1` and use it for as long as a subscription runs. A second configuration with the same
  > options cannot close a subscription of the first.
  """

  alias Wotex.Binding.HTTP.{Error, Headers}

  @default_max_request_bytes 1_048_576
  @default_max_response_bytes 4_194_304
  @default_max_event_bytes 1_048_576
  @default_max_header_count 64
  @default_max_header_bytes 65_536
  @default_max_uri_bytes 8_192

  @derive {Inspect,
           only: [
             :client_module,
             :headers,
             :max_request_bytes,
             :max_response_bytes,
             :max_event_bytes,
             :max_header_count,
             :max_header_bytes,
             :max_uri_bytes
           ]}
  @type t :: %__MODULE__{
          client_module: module(),
          client_config: term(),
          instance_ref: reference(),
          headers: Headers.t(),
          max_request_bytes: pos_integer(),
          max_response_bytes: pos_integer(),
          max_event_bytes: pos_integer(),
          max_header_count: pos_integer(),
          max_header_bytes: pos_integer(),
          max_uri_bytes: pos_integer()
        }

  @enforce_keys [
    :client_module,
    :client_config,
    :instance_ref,
    :headers,
    :max_request_bytes,
    :max_response_bytes,
    :max_event_bytes,
    :max_header_count,
    :max_header_bytes,
    :max_uri_bytes
  ]
  defstruct @enforce_keys

  @doc "Builds validated transport configuration around a supplied client port."
  @spec new(keyword()) :: {:ok, t()} | {:error, Error.t()}
  def new(opts) when is_list(opts) do
    if Keyword.keyword?(opts), do: build(opts), else: invalid_options()
  end

  def new(_), do: invalid_options()

  defp build(opts) do
    client = Keyword.get(opts, :client)
    headers = Keyword.get(opts, :headers, [])
    max_request_bytes = Keyword.get(opts, :max_request_bytes, @default_max_request_bytes)
    max_response_bytes = Keyword.get(opts, :max_response_bytes, @default_max_response_bytes)
    max_event_bytes = Keyword.get(opts, :max_event_bytes, @default_max_event_bytes)
    max_header_count = Keyword.get(opts, :max_header_count, @default_max_header_count)
    max_header_bytes = Keyword.get(opts, :max_header_bytes, @default_max_header_bytes)
    max_uri_bytes = Keyword.get(opts, :max_uri_bytes, @default_max_uri_bytes)

    with {:ok, client_module, client_config} <- validate_client(client),
         :ok <- positive_limit(max_request_bytes, :max_request_bytes),
         :ok <- positive_limit(max_response_bytes, :max_response_bytes),
         :ok <- positive_limit(max_event_bytes, :max_event_bytes),
         :ok <- positive_limit(max_header_count, :max_header_count),
         :ok <- positive_limit(max_header_bytes, :max_header_bytes),
         :ok <- positive_limit(max_uri_bytes, :max_uri_bytes),
         :ok <-
           Headers.validate_limits(
             headers,
             max_header_count,
             max_header_bytes,
             :configuration
           ),
         {:ok, normalized_headers} <- Headers.new(headers, :request) do
      {:ok,
       %__MODULE__{
         client_module: client_module,
         client_config: client_config,
         instance_ref: make_ref(),
         headers: normalized_headers,
         max_request_bytes: max_request_bytes,
         max_response_bytes: max_response_bytes,
         max_event_bytes: max_event_bytes,
         max_header_count: max_header_count,
         max_header_bytes: max_header_bytes,
         max_uri_bytes: max_uri_bytes
       }}
    end
  end

  defp invalid_options do
    {:error,
     Error.new(:invalid_config_options, :configuration, "configuration must be a keyword list")}
  end

  @doc "Returns the supplied client module and its non-credential configuration."
  @spec client(t()) :: {module(), term()}
  def client(%__MODULE__{client_module: module, client_config: config}), do: {module, config}

  @doc "Returns the non-secret identity of this immutable transport configuration."
  @spec instance_ref(t()) :: reference()
  def instance_ref(%__MODULE__{instance_ref: ref}), do: ref

  @doc "Returns validated static request fields."
  @spec headers(t()) :: Headers.t()
  def headers(%__MODULE__{headers: headers}), do: headers

  @doc "Returns the maximum encoded request-body size."
  @spec max_request_bytes(t()) :: pos_integer()
  def max_request_bytes(%__MODULE__{max_request_bytes: limit}), do: limit

  @doc "Returns the maximum complete response-body size."
  @spec max_response_bytes(t()) :: pos_integer()
  def max_response_bytes(%__MODULE__{max_response_bytes: limit}), do: limit

  @doc "Returns the maximum data size of one dispatched Server-Sent Event."
  @spec max_event_bytes(t()) :: pos_integer()
  def max_event_bytes(%__MODULE__{max_event_bytes: limit}), do: limit

  @doc "Returns the maximum request or response field count."
  @spec max_header_count(t()) :: pos_integer()
  def max_header_count(%__MODULE__{max_header_count: limit}), do: limit

  @doc "Returns the maximum aggregate field-name and field-value bytes."
  @spec max_header_bytes(t()) :: pos_integer()
  def max_header_bytes(%__MODULE__{max_header_bytes: limit}), do: limit

  @doc "Returns the maximum request-target size in bytes."
  @spec max_uri_bytes(t()) :: pos_integer()
  def max_uri_bytes(%__MODULE__{max_uri_bytes: limit}), do: limit

  @doc false
  @spec default_max_header_count() :: pos_integer()
  def default_max_header_count, do: @default_max_header_count

  @doc false
  @spec default_max_header_bytes() :: pos_integer()
  def default_max_header_bytes, do: @default_max_header_bytes

  @doc false
  @spec default_max_uri_bytes() :: pos_integer()
  def default_max_uri_bytes, do: @default_max_uri_bytes

  defp validate_client({module, config}) when is_atom(module) and not is_nil(module) do
    callbacks = [request: 3, subscribe: 4, close: 2]

    if Code.ensure_loaded?(module) and
         Enum.all?(callbacks, fn {name, arity} -> function_exported?(module, name, arity) end) do
      {:ok, module, config}
    else
      {:error,
       Error.new(
         :invalid_client,
         :configuration,
         "client must implement request/3, subscribe/4, and close/2"
       )}
    end
  end

  defp validate_client(_) do
    {:error,
     Error.new(
       :invalid_client,
       :configuration,
       "client must be a module and configuration tuple"
     )}
  end

  defp positive_limit(value, _) when is_integer(value) and value > 0, do: :ok

  defp positive_limit(_, name) do
    {:error,
     Error.new(:invalid_limit, :configuration, "byte limits must be positive integers", %{
       option: name
     })}
  end
end
