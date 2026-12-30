Code.require_file("support/client.exs", __DIR__)

alias Wotex.OPCUA
alias Wotex.OPCUA.{Bench.Client, Error, Interactions, Transport}
alias Wotex.Runtime.{Context, ExecutionContext, FormSelector, Request, Result}

fixture = &Jason.decode!(File.read!("priv/fixtures/interactions/#{&1}.json"))
doc = fixture.("thing")
vectors = fixture.("vectors")
endpoint = "opc.tcp://127.0.0.1:4840/server"
context = Context.new!(request_id: "method-bench")
execution = ExecutionContext.new(context, nil)
{:ok, profile} = OPCUA.profile(:interactions)

examples = %{
  "Int32 operands" => {"Int32", %{"type" => "integer", "maximum" => 100}, 11, 3, 101},
  "Double operands with decimal steps" =>
    {"Double", %{"type" => "number", "multipleOf" => 0.1}, 8.3, 0.3, 8.300000000000002}
}

inputs =
  Map.new(examples, fn {title, {type, schema, left, right, outside}} ->
    td_map =
      put_in(doc, ["actions", "subtract", "input", "properties"], %{
        "left" => schema,
        "right" => schema
      })

    {:ok, td} = Wotex.ThingDescription.from_map(td_map)
    {:ok, selection} = FormSelector.select(td, :action, "subtract", :invokeaction, [profile])

    route = %{
      kind: :action,
      name: "subtract",
      object_id: "ns=2;i=100",
      namespaces: %{2 => "urn:cell"},
      href: hd(doc["actions"]["subtract"]["forms"])["href"],
      inputs: [{"left", type}, {"right", type}],
      outputs: [{"difference", "Int32"}]
    }

    {:ok, config} = Interactions.new(td, [route])
    request = &Request.from_selection(selection, context, %{"left" => &1, "right" => right})

    options = [
      client: Client,
      interactions: config,
      target: endpoint,
      endpoint: endpoint,
      security_mode: :sign_and_encrypt,
      security_policy: :basic256sha256,
      method: %{namespace_array: vectors["namespace_array"], reply: vectors["reply"]}
    ]

    {title, %{options: options, valid: request.(left), invalid: request.(outside)}}
  end)

Benchee.run(
  %{
    "accepted Method" => fn input ->
      {:ok, %Result{payload: %{"difference" => 8}}} =
        Transport.request(input.valid, execution, input.options)
    end,
    "input outside DataSchema" => fn input ->
      {:error, %Error{code: :invalid_arguments, effect: :none}} =
        Transport.request(input.invalid, execution, input.options)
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
     file: "bench/output/method.md",
     title: "# OPC UA Method validation and Runtime transport",
     description: """
     Each request revalidates the Thing Description, explicit route, Form,
     wire types and input DataSchema. An accepted request also checks the
     NamespaceArray and projects a bounded Int32 output from an in-process
     client. There is no network, native worker or secure channel in this benchmark.
     """}
  ]
)
