# The HTTP binding is optional. The base Lab does not load it.
if Code.ensure_loaded?(Wotex.Binding.HTTP.Client) do
  defmodule Wotex.Lab.Adapters.HTTP.HeaderKey do
    @moduledoc """
    Supplies a named API key for one verified HTTPS exchange with `Wotex.Lab.Adapters.HTTP.ReqClient`.

    Choose a single security scheme in the Thing Description. For example,
    `"sensor"` can declare `%{"scheme" => "apikey", "in" => "header", "name" => "X-Sensor-Key"}`.
    Pass the provider and your own lookup function to the Runtime.

        {Wotex.Lab.Adapters.HTTP.HeaderKey,
         %{
           keys: %{
             "sensor" => %{
               reference: "sensor-reader",
               field: "x-sensor-key",
               audience: "https://sensor.example:8443"
             }
           },
           lookup: lookup
         }}

    Set the same `:audience` on the HTTP client. Use its verified TLS
    connection, without a custom Finch pool. The field must be `apikey`
    or a lower-case extension ending in `-key` or `-token`. The provider
    checks the Form before calling `lookup.(reference)`. Return
    `{:ok, bytes}` with 1–4096 visible ASCII bytes, or `:error`.

    The client also checks the final destination and header limits. It
    removes the named field from response headers. Use a trusted peer and
    validate its response body separately. A new subscription resolves
    the key again. Keep key material out of configuration and telemetry.
    """

    @behaviour Wotex.Runtime.Credentials

    alias Wotex.Binding.HTTP.{Headers, Request}
    alias Wotex.Form
    alias Wotex.Lab.Error
    alias Wotex.Runtime.Context

    @field ~r/\A(?:apikey|[a-z][a-z0-9]*(?:-[a-z0-9]+)*-(?:key|token))\z/
    @visible ~r/\A[!-~]+\z/

    @opaque t :: %__MODULE__{field: String.t(), audience: String.t(), value: binary()}
    @derive {Inspect, only: []}
    @enforce_keys [:field, :audience, :value]
    defstruct [:field, :audience, :value]

    @impl Wotex.Runtime.Credentials
    @spec resolve(map(), Form.t(), Context.t(), term()) :: {:ok, t()} | {:error, Error.t()}
    def resolve(
          %{names: [name], definitions: definitions},
          %Form{} = form,
          %Context{},
          %{keys: keys, lookup: lookup}
        )
        when is_binary(name) and byte_size(name) in 1..128 and is_map(keys) and
               is_map(definitions) and is_function(lookup, 1) do
      with true <- String.valid?(name),
           %{^name => %{"scheme" => "apikey", "in" => "header", "name" => declared}} <- definitions,
           %{^name => %{field: field, reference: reference, audience: audience}} <- keys,
           true <- matches?(field, declared),
           true <- reference not in [nil, false, "", [], %{}, {}],
           {:ok, origin} <- origin(audience),
           true <- same_origin?(origin, Form.href(form)),
           {:ok, value} <- lookup.(reference),
           true <- valid_value?(value) do
        {:ok, %__MODULE__{field: field, audience: origin, value: value}}
      else
        _ -> invalid()
      end
    catch
      _, _ -> invalid()
    end

    def resolve(_, _, _, _), do: invalid()

    # Check the mapped target and client independently of the selected Form.
    @doc false
    @spec attach(term(), Request.t(), map(), String.t()) ::
            {:ok, Headers.t(), String.t()} | {:error, Error.t()} | :not_applicable
    def attach(
          %__MODULE__{field: field, audience: target, value: value},
          request,
          %{audience: audience, finch: nil},
          target
        ) do
      with {:ok, ^target} <- origin(audience),
           true <- valid_field?(field) and valid_value?(value),
           {:ok, fields} <- Headers.new([{field, value} | Request.headers(request)]),
           true <- within_limits?(fields, request) do
        {:ok, fields, field}
      else
        _ -> invalid()
      end
    end

    def attach(%__MODULE__{}, _, _, _), do: invalid()
    def attach(_, _, _, _), do: :not_applicable

    defp matches?(field, declared) do
      valid_field?(field) and is_binary(declared) and byte_size(declared) == byte_size(field) and
        String.downcase(declared, :ascii) == field
    end

    defp valid_field?(field) do
      is_binary(field) and byte_size(field) in 1..64 and Regex.match?(@field, field) and
        not String.starts_with?(field, ["proxy-", "sec-"])
    end

    defp valid_value?(value),
      do: is_binary(value) and byte_size(value) in 1..4_096 and Regex.match?(@visible, value)

    defp origin(audience) when is_binary(audience) and byte_size(audience) in 1..2_048 do
      case URI.new(audience) do
        {:ok, %URI{path: path, query: nil} = uri} when path in [nil, "", "/"] ->
          https_origin(uri)

        _ ->
          :error
      end
    end

    defp origin(_), do: :error

    defp same_origin?(origin, href) when is_binary(href) and byte_size(href) in 1..8_192 do
      case URI.new(href) do
        {:ok, uri} -> https_origin(URI.merge(origin, uri)) == {:ok, origin}
        _ -> false
      end
    end

    defp same_origin?(_, _), do: false

    defp https_origin(
           %URI{scheme: "https", userinfo: nil, fragment: nil, host: host, port: port} = uri
         )
         when is_binary(host) and host != "" and (is_nil(port) or port in 1..65_535) do
      {:ok, URI.to_string(%{uri | path: nil, query: nil})}
    end

    defp https_origin(_), do: :error

    defp within_limits?(fields, request) do
      length(fields) <= Request.max_header_count(request) and
        Enum.sum_by(fields, fn {name, value} -> byte_size(name) + byte_size(value) end) <=
          Request.max_header_bytes(request)
    end

    defp invalid do
      {:error, Error.new(:invalid_header_key, :credentials, "HTTPS header key unavailable")}
    end
  end
end
