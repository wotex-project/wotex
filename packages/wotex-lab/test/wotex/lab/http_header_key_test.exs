defmodule Wotex.Lab.HTTPHeaderKeyTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Binding.HTTP
  alias Wotex.Binding.HTTP.{Request, Response}
  alias Wotex.{Form, Lab, ThingDescription}
  alias Wotex.Lab.Adapters.HTTP.{HeaderKey, ReqClient}
  alias Wotex.Lab.Test.HttpServer
  alias Wotex.Runtime.{ConsumedThing, Context, Result, Subscription}

  @name "reader"
  @field "x-sensor-key"
  @scheme %{"scheme" => "apikey", "in" => "header", "name" => "X-Sensor-Key"}
  @selection %{names: [@name], definitions: %{@name => @scheme}}
  @reference "temporary-sensor-slot"
  @first "fixture-secret-one"
  @second "fixture-secret-two"
  @origin "https://sensor.example:8443"

  test "one explicitly selected header uses the matching reference once" do
    for href <- ["reading", "/reading", @origin <> "/v?q=1", "//sensor.example:8443/v"] do
      config =
        provider(@origin <> "/", fn reference ->
          send(self(), {:resolved, reference})
          {:ok, @first}
        end)

      assert {:ok, key} = resolve(href, config)
      assert_receive {:resolved, @reference}
      refute_received {:resolved, _}
      refute inspect(key) =~ @first
      refute inspect(key) =~ @reference
    end
  end

  test "invalid selections, fields and destinations never trigger a lookup" do
    config =
      provider(@origin, fn _ ->
        send(self(), :lookup)
        {:ok, @first}
      end)

    for name <- [nil, "", <<255>>, String.duplicate("n", 129)] do
      selection = %{names: [name], definitions: %{name => @scheme}}
      invalid(resolve("reading", %{config | keys: %{name => config.keys[@name]}}, selection))
    end

    for selection <- [
          %{},
          %{@selection | names: []},
          %{@selection | names: [@name, @name]},
          %{@selection | definitions: %{}},
          selection(%{@scheme | "scheme" => "basic"}),
          selection(Map.delete(@scheme, "in")),
          selection(%{@scheme | "in" => "query"}),
          selection(%{@scheme | "name" => "other-key"})
        ] do
      invalid(resolve("reading", config, selection))
    end

    for field <- [
          "",
          "X-Sensor-Key",
          "authorization",
          "cookie",
          "host",
          "content-length",
          "sec-websocket-key",
          "proxy-token",
          "1-key",
          "x--key",
          "x-ä-key",
          "a-key\n",
          "a_key",
          "key",
          String.duplicate("x", 61) <> "-key",
          7
        ] do
      invalid(
        resolve(
          "reading",
          put_in(config, [:keys, @name, :field], field),
          selection(%{@scheme | "name" => field})
        )
      )
    end

    for href <- [
          "http://sensor.example:8443",
          "//other.example/v",
          "//sensor.example/v",
          "https://sensor.example:8444",
          "https://user@sensor.example:8443/v",
          "https://other.example/",
          "/v#fragment",
          String.duplicate("x", 8_193),
          "///reading"
        ] do
      invalid(resolve(href, config))
    end

    for audience <- [
          nil,
          "",
          "https://",
          "http://sensor.example",
          "/v",
          @origin <> "?q=1",
          @origin <> "#x",
          @origin <> "/v",
          "https://user@sensor.example",
          "https://sensor.example:0",
          "https://sensor.example:65536",
          "https://" <> String.duplicate("a", 2_041)
        ] do
      invalid(resolve("reading", put_in(config, [:keys, @name, :audience], audience)))
    end

    for bad <- [
          nil,
          %{},
          %{config | lookup: nil},
          %{config | keys: %{}},
          put_in(config, [:keys, @name, :reference], nil)
        ] do
      invalid(resolve("reading", bad))
    end

    refute_received :lookup
  end

  test "lookup failures and unsuitable bytes produce the same fixed error" do
    for result <- [
          "",
          "x y",
          "x\r\n",
          "x\t",
          <<127>>,
          <<255>>,
          "é",
          String.duplicate("x", 4_097),
          nil
        ] do
      invalid(resolve("v", provider(@origin, fn _ -> {:ok, result} end)))
    end

    for lookup <- [
          fn _ -> {:error, @reference} end,
          fn _ -> raise @first end,
          fn _ -> throw(@first) end,
          fn _ -> exit(@first) end
        ] do
      invalid(resolve("v", provider(@origin, lookup)))
    end
  end

  test "default ports, IPv6 and the allowed field and value boundaries work" do
    name = String.duplicate("é", 64)
    config = provider(@origin, fn _ -> {:ok, @first} end)
    selection = %{names: [name], definitions: %{name => @scheme}}
    keys = %{name => config.keys[@name]}
    assert {:ok, _} = resolve(String.duplicate("x", 8_192), %{config | keys: keys}, selection)

    for {origin, href} <- [
          {"https://sensor.example:443", "//sensor.example/v"},
          {"https://[::1]:8443", "https://[::1]:8443/v"}
        ],
        field <- ["apikey", "x-token", String.duplicate("x", 60) <> "-key"],
        value <- ["!", String.duplicate("~", 4_096)] do
      config = provider(origin, fn _ -> {:ok, value} end)
      config = put_in(config, [:keys, @name, :field], field)
      assert {:ok, _} = resolve(href, config, selection(%{@scheme | "name" => field}))
    end
  end

  defp selection(definition), do: %{@selection | definitions: %{@name => definition}}

  defp provider(origin, lookup) do
    %{keys: %{@name => %{field: @field, reference: @reference, audience: origin}}, lookup: lookup}
  end

  defp resolve(href, config, selection \\ @selection) do
    {:ok, form} = Form.new(%{"href" => href})
    HeaderKey.resolve(selection, form, Context.new!(request_id: "key"), config)
  end

  defp invalid(result) do
    assert {:error, %Lab.Error{code: :invalid_header_key, phase: :credentials}} = result
    assert_private(result)
  end

  defp assert_private(term) do
    for pattern <- [@first, @second, @reference, "denied-fixture"] do
      assert :binary.match(:erlang.term_to_binary(term), pattern) == :nomatch
    end
  end

  describe "HTTPS" do
    setup do
      dir = Path.expand("../../fixtures/tls", __DIR__)

      {:ok, server} =
        HttpServer.start(self(),
          scheme: :https,
          certfile: Path.join(dir, "localhost-cert.pem"),
          keyfile: Path.join(dir, "localhost-key.pem")
        )

      origin = "https://localhost:#{server.port}"
      client = %{audience: origin, tls_ca_certfile: Path.join(dir, "ca-cert.pem")}
      {:ok, key} = resolve("key/reading", provider(origin, fn _ -> {:ok, @first} end))
      %{server: server, origin: origin, client: client, key: key}
    end

    test "only the selected verified origin receives the key", %{
      origin: origin,
      key: key,
      client: client
    } do
      read = request(origin <> "/key/reading")
      stream = request(origin <> "/key/events", [], stream?: true)
      wrong = request("https://localhost:1/key/reading")
      insecure = request(String.replace(origin, "https:", "http:") <> "/key/reading")

      for config <- [
            Map.delete(client, :audience),
            %{client | audience: @origin},
            Map.put(client, :finch, :custom)
          ] do
        invalid(ReqClient.request(read, key, config))
        invalid(ReqClient.subscribe(stream, key, self(), config))
      end

      invalid(ReqClient.request(wrong, key, client))
      invalid(ReqClient.request(insecure, key, client))
      invalid(ReqClient.request(read, %{key | value: "\r\n"}, client))
      invalid(ReqClient.request(read, %{key | field: "authorization"}, client))

      assert {:error, :unsupported_credential} = ReqClient.request(read, %{@name => key}, client)

      assert {:error, :transport_failed} =
               ReqClient.request(read, key, Map.delete(client, :tls_ca_certfile))

      hosted =
        Map.merge(client, %{profile: :hosted, resolver: fn _, _ -> {:ok, [{127, 0, 0, 1}]} end})

      assert {:error, :destination_not_admitted} = ReqClient.request(read, key, hosted)
      refute_received {:key_request, _, _}
    end

    test "conflicts and over-limit keys fail before the exchange", %{
      origin: origin,
      key: key,
      client: client
    } do
      url = origin <> "/key/reading"
      bytes = byte_size(@field) + byte_size(@first)
      invalid(ReqClient.request(request(url, [{"X-Sensor-Key", "other"}]), key, client))

      invalid(
        ReqClient.request(request(url, [{"accept", "*/*"}], max_header_count: 1), key, client)
      )

      invalid(ReqClient.request(request(url, [], max_header_bytes: bytes - 1), key, client))

      invalid(
        ReqClient.subscribe(
          request(origin <> "/key/events", [],
            stream?: true,
            max_header_bytes: bytes - 1
          ),
          key,
          self(),
          client
        )
      )

      refute_received {:key_request, _, _}

      assert {:ok, response} =
               ReqClient.request(
                 request(url, [], max_header_bytes: bytes, max_header_count: 1),
                 key,
                 client
               )

      assert_receive {:key_request, "reading", [@first]}
      assert %Response{status: 200, body: "21.5"} = response
      assert_private(response)
    end

    test "redirects and refused handshakes never forward a key or return its echo", ctx do
      assert {:ok, %Response{status: 302} = response} =
               ReqClient.request(request(ctx.origin <> "/key/redirect"), ctx.key, ctx.client)

      assert_receive {:key_request, "redirect", [@first]}
      assert_private(response)

      consumed = consume(ctx, fn @reference -> {:ok, "denied-fixture"} end)
      pid = subscribe(consumed, :denied)
      assert_receive {:key_request, "events", ["denied-fixture"]}, 2_000
      assert_receive {:wotex_runtime, :denied, {:error, error}}, 2_000
      assert error.code == :transport_subscribe_failed
      assert_private(error)
      monitor = Process.monitor(pid)
      assert_receive {:DOWN, ^monitor, :process, ^pid, _}, 2_000
      refute_received {:key_request, _, _}
    end

    test "a Property and an explicitly reopened Event use the current value", ctx do
      watch_http()
      {:ok, current} = Agent.start_link(fn -> @first end)
      consumed = consume(ctx, fn @reference -> {:ok, Agent.get(current, & &1)} end)

      assert {:ok, %Result{payload: 21.5} = result} =
               ConsumedThing.read_property(consumed, "reading", Context.new!(request_id: "read"))

      assert_receive {:key_request, "reading", [@first]}
      assert_private(result)
      assert_span(:request)

      pid = open_event(consumed, ctx.server, :initial, @first)
      monitor = Process.monitor(pid)
      HttpServer.close_stream(ctx.server.controller)
      assert_receive {:wotex_runtime, :initial, {:status, :transport_down}}, 2_000
      assert_receive {:DOWN, ^monitor, :process, ^pid, {:shutdown, :transport_down}}, 2_000
      refute_received {:key_request, _, _}

      Agent.update(current, fn _ -> @second end)
      reopened = open_event(consumed, ctx.server, :reopened, @second)
      assert :ok = Subscription.stop(reopened)
      refute Process.alive?(reopened)
      HttpServer.close_stream(ctx.server.controller)
      Agent.stop(current)
      refute_received {:key_request, _, _}
    end
  end

  defp request(url, headers \\ [], opts \\ []) do
    operation = if opts[:stream?], do: :subscribeevent, else: :readproperty

    {:ok, request} =
      Request.new(
        "GET",
        url,
        headers,
        nil,
        [
          request_id: "header",
          operation: operation,
          max_response_bytes: 1_024,
          max_event_bytes: 1_024
        ] ++ opts
      )

    request
  end

  defp consume(ctx, lookup) do
    {:ok, td} =
      ThingDescription.from_map(%{
        "@context" => Wotex.td_context_1_1(),
        "id" => "urn:wotex:lab:header",
        "title" => "HTTPS reader",
        "base" => ctx.origin <> "/",
        "security" => [@name],
        "securityDefinitions" => %{@name => @scheme},
        "properties" => %{
          "reading" => %{
            "type" => "number",
            "forms" => [
              %{
                "href" => "key/reading",
                "op" => "readproperty",
                "contentType" => "application/json"
              }
            ]
          }
        },
        "events" => %{
          "change" => %{
            "data" => %{"type" => "number"},
            "forms" => [
              %{
                "href" => "key/events",
                "contentType" => "application/json",
                "subprotocol" => "sse",
                "op" => ["subscribeevent", "unsubscribeevent"]
              }
            ]
          }
        }
      })

    {:ok, profile} = HTTP.profile()
    {:ok, config} = HTTP.config(client: {ReqClient, ctx.client})

    {:ok, consumed} =
      ConsumedThing.new(td,
        profiles: [profile],
        transports: %{profile.id => HTTP.transport(config)},
        credentials: {HeaderKey, provider(ctx.origin, lookup)}
      )

    consumed
  end

  defp subscribe(consumed, id) do
    context = Context.new!(request_id: "event")

    {:ok, spec} =
      ConsumedThing.event_subscription_child_spec(consumed, "change", context,
        id: id,
        receiver: self(),
        restart: :temporary
      )

    start_supervised!(spec)
  end

  defp open_event(consumed, server, id, key) do
    pid = subscribe(consumed, id)
    assert_receive {:key_request, "events", [^key]}, 2_000
    assert_receive {:stream_opened, []}, 2_000
    assert_span(:subscription)
    HttpServer.push(server.controller, "data: 22\n\n")
    assert_receive {:wotex_runtime, ^id, {:ok, 22, metadata}}, 2_000
    assert_private({metadata, :sys.get_state(pid).handle})
    pid
  end

  defp watch_http do
    ref = make_ref()

    names =
      for op <- [:request, :subscription],
          step <- [:start, :stop],
          do: [:wotex, :lab, :http, op, step]

    :ok = :telemetry.attach_many(ref, names, &__MODULE__.observe/4, self())
    on_exit(fn -> :telemetry.detach(ref) end)
  end

  @doc false
  @spec observe(list(), map(), map(), pid()) :: :ok
  def observe([:wotex, :lab, :http, op, step], measurements, metadata, owner) do
    send(owner, {:http_span, op, step, measurements, metadata})
    :ok
  end

  defp assert_span(op) do
    for step <- [:start, :stop] do
      assert_receive {:http_span, ^op, ^step, measurements, metadata}, 2_000
      assert_private({measurements, metadata})
    end
  end
end
