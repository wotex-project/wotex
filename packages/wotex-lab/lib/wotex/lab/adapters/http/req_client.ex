# Compiled only when the optional package behind this seam is present;
# the base package stays usable without it.
if Code.ensure_loaded?(Wotex.Binding.HTTP.Client) do
  defmodule Wotex.Lab.Adapters.HTTP.ReqClient do
    @moduledoc """
    Connects Wotex to HTTP with Req and Finch.

    This is a `Wotex.Binding.HTTP.Client`. It does not follow redirects or try again, and stops reading when an answer is too
    large. For events, it uses `Wotex.Lab.Adapters.HTTP.SSE.Session`.

    Cookies in an answer are ignored. A field that is sent more than once is joined with commas.

    ## Passwords

    A credential is `nil`, `{:bearer, token}`, `{:basic, user, password}`, or a map from the name of a security scheme to one
    of these. For a named API key over HTTPS, use
    `Wotex.Lab.Adapters.HTTP.HeaderKey` directly as the credential provider.
    Each credential is used for one request.

    ## Profiles

    | Profile | Use |
    | --- | --- |
    | `:local` | Your own computer. `tls_ca_certfile` can name the certificate authority of a test server |
    | `:hosted` | The internet |

    With `:hosted`, set `:audience` to the only server that may be used. Its name is looked up once, and an address in a
    private network is refused, also if a public one is in the same answer. The connection then uses that address, so that a
    second look-up cannot return another one. Certificates are always checked.
    """

    @behaviour Wotex.Binding.HTTP.Client

    alias Wotex.Binding.HTTP.{Headers, Request, Response}
    alias Wotex.Lab.Adapters.HTTP.HeaderKey
    alias Wotex.Lab.Adapters.HTTP.SSE.Session
    alias Wotex.Lab.Network.Destination
    alias Wotex.Lab.Telemetry
    alias Wotex.Runtime.Context

    @methods %{
      "GET" => :get,
      "PUT" => :put,
      "POST" => :post,
      "DELETE" => :delete,
      "PATCH" => :patch,
      "HEAD" => :head
    }

    @impl Wotex.Binding.HTTP.Client
    def request(%Request{} = request, credential, config) do
      with {:ok, config} <- normalize_config(config),
           {:ok, destination} <- Destination.admit(Request.uri(request), config),
           {:ok, method} <- method(Request.method(request)),
           {:ok, headers, private} <- client_headers(request, credential, config, destination),
           {:ok, budget} <- budget(request, config) do
        limit = Request.max_response_bytes(request)

        options =
          [
            method: method,
            url: destination.url,
            headers: headers,
            body: Request.body(request),
            redirect: false,
            retry: false,
            decode_body: false,
            receive_timeout: budget,
            into: &collect(&1, &2, limit)
          ] ++ connection(config, destination, budget)

        Telemetry.span(:http, :request, %{operation: method, profile: :http}, fn ->
          options
          |> Req.request()
          |> finite_response(private)
        end)
      end
    end

    defp finite_response({:ok, %Req.Response{body: :too_large}}, _),
      do: {:error, :response_too_large}

    defp finite_response(
           {:ok, %Req.Response{status: status, headers: headers, body: body}},
           private
         )
         when is_binary(body) do
      with {:ok, fields} <- response_fields(headers, private) do
        Response.new(status, fields, body)
      end
    end

    defp finite_response({:ok, %Req.Response{}}, _), do: {:error, :unexpected_body}
    defp finite_response({:error, %{reason: :timeout}}, _), do: {:error, :timeout}
    defp finite_response({:error, _}, _), do: {:error, :transport_failed}

    @impl Wotex.Binding.HTTP.Client
    def subscribe(%Request{} = request, credential, owner, config) when is_pid(owner) do
      with {:ok, config} <- normalize_config(config),
           {:ok, destination} <- Destination.admit(Request.uri(request), config),
           {:ok, method} <- method(Request.method(request)),
           {:ok, headers, private} <- client_headers(request, credential, config, destination),
           {:ok, budget} <- budget(request, config) do
        options =
          [
            method: method,
            url: destination.url,
            headers: headers,
            redirect: false,
            retry: false,
            decode_body: false,
            receive_timeout: :infinity
          ] ++ connection(config, destination, budget)

        parser = [
          private_header: private,
          max_line_bytes: config.max_line_bytes,
          max_event_bytes: Request.max_event_bytes(request)
        ]

        Telemetry.span(:http, :subscription, %{operation: method, profile: :http}, fn ->
          open_session(options, owner, parser, config.handshake_timeout)
        end)
      end
    end

    defp open_session(options, owner, parser, handshake_timeout) do
      with {:ok, session, status, response_headers} <-
             Session.open(options, owner, parser, handshake_timeout) do
        case handshake_response(status, response_headers) do
          {:ok, response} ->
            {:ok, session, response}

          {:error, _} = error ->
            :ok = Session.close(session)
            error
        end
      end
    end

    defp handshake_response(status, headers) do
      with {:ok, fields} <- response_fields(headers), do: Response.new(status, fields, "")
    end

    @impl Wotex.Binding.HTTP.Client
    def close(session, _) when is_pid(session), do: Session.close(session)
    def close(_, _), do: {:error, :invalid_handle}

    defp collect({:data, data}, {req, %Req.Response{body: body} = resp}, limit)
         when is_binary(body) do
      if byte_size(body) + byte_size(data) > limit do
        {:halt, {req, %{resp | body: :too_large}}}
      else
        {:cont, {req, %{resp | body: body <> data}}}
      end
    end

    defp collect({:data, _}, acc, _), do: {:halt, acc}

    defp method(name) do
      case Map.fetch(@methods, name) do
        {:ok, method} -> {:ok, method}
        :error -> {:error, :unsupported_method}
      end
    end

    defp client_headers(request, credential, config, destination) do
      case HeaderKey.attach(credential, request, config, destination.origin) do
        :not_applicable ->
          with {:ok, headers} <- authorize(Request.headers(request), credential),
               do: {:ok, headers, nil}

        result ->
          result
      end
    end

    defp authorize(headers, nil), do: {:ok, headers}

    defp authorize(headers, {:bearer, token}) when is_binary(token),
      do: {:ok, [{"authorization", "Bearer " <> token} | headers]}

    defp authorize(headers, {:basic, user, password}) when is_binary(user) and is_binary(password),
      do: {:ok, [{"authorization", "Basic " <> Base.encode64(user <> ":" <> password)} | headers]}

    defp authorize(headers, credentials) when is_map(credentials) and not is_struct(credentials) do
      Enum.reduce_while(credentials, {:ok, headers}, fn {_, credential}, {:ok, acc} ->
        case authorize(acc, credential) do
          {:ok, next} -> {:cont, {:ok, next}}
          error -> {:halt, error}
        end
      end)
    end

    defp authorize(_, _), do: {:error, :unsupported_credential}

    defp budget(request, config) do
      case Request.deadline(request) do
        nil ->
          {:ok, config.receive_timeout}

        deadline when is_integer(deadline) ->
          remaining(Context.remaining_ms(deadline, System.monotonic_time(:millisecond)))

        %DateTime{} = deadline ->
          remaining(Context.remaining_ms(deadline, DateTime.utc_now()))
      end
    end

    defp remaining(0), do: {:error, :timeout}
    defp remaining(ms) when is_integer(ms), do: {:ok, ms}
    defp remaining({:error, _}), do: {:error, :timeout}

    defp connection(%{finch: nil}, destination, budget) do
      options =
        Keyword.put(
          destination.connect_options,
          :timeout,
          min(budget, destination.connect_options[:timeout])
        )

      [connect_options: options]
    end

    defp connection(%{finch: name}, _, _), do: [finch: [name: name]]

    # Cookies are never used here, and `Headers` refuses them. A field that a server sends more
    # than once means the same as one field with commas (RFC 9110, section 5.3).
    defp response_fields(headers, private \\ nil) do
      headers
      |> Enum.reject(fn {name, _} -> String.downcase(name, :ascii) in ["set-cookie", private] end)
      |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))
      |> Enum.map(fn {name, values} -> {name, Enum.join(List.flatten(values), ", ")} end)
      |> Headers.new(:response)
    end

    defp normalize_config(config) when is_map(config) or is_list(config) do
      config = Map.new(config)

      normalized = %{
        receive_timeout: Map.get(config, :receive_timeout, 5_000),
        connect_timeout: Map.get(config, :connect_timeout, 5_000),
        handshake_timeout: Map.get(config, :handshake_timeout, 5_000),
        max_line_bytes: Map.get(config, :max_line_bytes, 65_536),
        finch: Map.get(config, :finch),
        profile: Map.get(config, :profile, :local),
        audience: Map.get(config, :audience),
        resolver: Map.get(config, :resolver, &:inet.getaddrs/2),
        tls_ca_certfile: Map.get(config, :tls_ca_certfile)
      }

      allowed = Map.keys(normalized)

      if Enum.all?(Map.keys(config), &(&1 in allowed)) and valid_config?(normalized),
        do: {:ok, normalized},
        else: {:error, :invalid_config}
    rescue
      _ -> {:error, :invalid_config}
    end

    defp normalize_config(_), do: {:error, :invalid_config}

    defp valid_config?(config) do
      Enum.all?([
        timeout?(config.receive_timeout),
        timeout?(config.connect_timeout),
        timeout?(config.handshake_timeout),
        is_integer(config.max_line_bytes) and config.max_line_bytes in 1..1_048_576,
        is_nil(config.finch) or is_atom(config.finch),
        config.profile in [:local, :hosted],
        is_nil(config.audience) or is_binary(config.audience),
        is_function(config.resolver, 2),
        is_nil(config.tls_ca_certfile) or is_binary(config.tls_ca_certfile),
        config.profile == :local or is_nil(config.finch)
      ])
    end

    defp timeout?(value), do: is_integer(value) and value in 1..60_000
  end
end
