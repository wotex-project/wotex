# All inputs are synthetic. Neither the lookup nor the HTTP client opens a socket.
alias Wotex.Binding.HTTP.Request
alias Wotex.Form
alias Wotex.Lab.Adapters.HTTP.HeaderKey
alias Wotex.Runtime.Context

origin = "https://sensor.example:8443"
context = Context.new!(request_id: "bench")
{:ok, form} = Form.new(%{"href" => "reading"})
{:ok, other} = Form.new(%{"href" => "https://elsewhere.example/reading"})
client = %{finch: nil, audience: origin}

{:ok, request} =
  Request.new("GET", origin <> "/reading", [{"accept", "application/json"}], nil,
    request_id: "bench",
    operation: :readproperty,
    max_response_bytes: 1_024,
    max_event_bytes: 1_024
  )

inputs =
  for {name, field, size} <- [
        {"typical", "x-sensor-key", 32},
        {"maximum", String.duplicate("x", 60) <> "-key", 4_096}
      ],
      into: %{} do
    value = String.duplicate("k", size)
    scheme = %{"scheme" => "apikey", "in" => "header", "name" => String.upcase(field)}
    selected = %{names: ["read"], definitions: %{"read" => scheme}}
    entry = %{field: field, reference: :reading, audience: origin}
    config = %{keys: %{"read" => entry}, lookup: fn :reading -> {:ok, value} end}
    {:ok, credential} = HeaderKey.resolve(selected, form, context, config)
    {:ok, [{^field, ^value} | _], ^field} = HeaderKey.attach(credential, request, client, origin)
    {:error, %{code: :invalid_header_key}} = HeaderKey.resolve(selected, other, context, config)
    {name, {selected, config}}
  end

Benchee.run(
  %{
    "resolve and add header" => fn {selected, config} ->
      {:ok, key} = HeaderKey.resolve(selected, form, context, config)
      {:ok, _, _} = HeaderKey.attach(key, request, client, origin)
      :ok
    end,
    "reject different origin" => fn {selected, config} ->
      {:error, _} = HeaderKey.resolve(selected, other, context, config)
      :ok
    end
  },
  inputs: inputs,
  warmup: 1,
  time: 3,
  memory_time: 1,
  reduction_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/http_header_key.md",
     title: "# HTTPS header keys",
     description: """
     Select one API key and prepare an HTTP request with an existing
     Accept field. The short case uses a 32-byte value. The maximum case
     uses a 64-byte field and a 4096-byte value. The rejected Form has a
     different HTTPS origin and fails before lookup. Input construction,
     TLS and network I/O are outside the measurement.
     """}
  ]
)
