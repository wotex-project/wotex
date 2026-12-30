defmodule Wotex.OPCUA.Interactions do
  @moduledoc """
  Binds an explicit set of approved Method and Event routes to one Thing Description.

  Supply the returned value as `:interactions` to `Wotex.OPCUA.Transport` with
  the `:interactions` binding profile, a persistent client and SignAndEncrypt
  settings. Replace the consumer and routes together when the description changes.
  The host owns authorization. Every Session must verify its NamespaceArray.

  Each route has `:kind`, `:name`, `:href` and `:namespaces`. Action routes
  also carry `:object_id` and two ordered lists, `:inputs` and `:outputs`,
  of pairs such as `{"count", "UInt32"}`. Names and types are case sensitive.
  """
  alias Wotex.{Form, ThingDescription}
  alias Wotex.OPCUA.{Address, Error}
  alias Wotex.Runtime.Request

  @derive {Inspect, only: []}
  @enforce_keys [:td, :routes]
  defstruct @enforce_keys
  @opaque t :: %__MODULE__{td: ThingDescription.t(), routes: [map()]}
  @types %{
    "Boolean" => "boolean",
    "UInt32" => "integer",
    "Int32" => "integer",
    "Double" => "number"
  }
  @keys ~w(kind name href namespaces)a
  @actions @keys ++ ~w(inputs outputs object_id)a

  @doc "Validates explicit host routes against a TD 1.1 document without I/O."
  @spec new(term(), term()) :: {:ok, t()} | {:error, Error.t()}
  def new(%ThingDescription{} = td, routes) when is_list(routes) and length(routes) in 1..32 do
    with {:ok, _} <- ThingDescription.validate(td),
         true <- Enum.all?(routes, &(is_map(&1) and not is_struct(&1))),
         true <- length(Enum.uniq_by(routes, &{&1.kind, &1.name})) == length(routes),
         :ok <- validate_routes(routes, ThingDescription.to_map(td)) do
      {:ok, %__MODULE__{td: td, routes: routes}}
    else
      {:error, %Error{}} = error -> error
      _ -> invalid()
    end
  rescue
    _ -> invalid()
  end

  def new(_, _), do: invalid()

  defp validate_routes(routes, doc) do
    Enum.reduce_while(routes, :ok, fn r, _ ->
      case bind(r, doc) do
        {:ok, _} -> {:cont, :ok}
        e -> {:halt, e}
      end
    end)
  end

  @doc false
  @spec route(term(), term()) :: {:ok, map()} | {:error, Error.t()}
  def route(%__MODULE__{td: td, routes: routes} = config, %Request{} = request) do
    with {:ok, ^config} <- new(td, routes),
         {:ok, profile} <- Wotex.OPCUA.profile(:interactions),
         true <- request.profile === profile,
         %{} = r <-
           Enum.find(
             routes,
             &(&1.kind == request.affordance_type and &1.name === request.affordance_name)
           ),
         {:ok, bound} <- bind(r, ThingDescription.to_map(td)),
         true <-
           request.operation in bound.operations and request.form === bound.form and
             request.resolved_href === bound.href do
      {:ok, bound}
    else
      _ -> {:error, Error.new(:unsupported_operation)}
    end
  end

  def route(_, _), do: {:error, Error.new(:unsupported_operation)}

  defp bind(%{kind: kind, name: n, href: href, namespaces: ns} = route, doc)
       when kind in [:action, :event] and byte_size(n) in 1..128 and byte_size(href) in 1..4096 do
    {section, keys, ops} =
      case kind do
        :action -> {"actions", @actions, [:invokeaction]}
        :event -> {"events", @keys, [:subscribeevent, :unsubscribeevent]}
      end

    with true <- Enum.sort(Map.keys(route)) == Enum.sort(keys) and namespaces?(ns),
         %{"forms" => forms} = aff <- get_in(doc, [section, n]),
         [raw] <- Enum.filter(forms, &matches?(&1, doc, href, ops)),
         false <- Map.has_key?(raw, "contentType"),
         {:ok, form} <- Form.new(raw, for: kind),
         {:ok, target, node} <- address(href, ns),
         :ok <- signature(route, aff) do
      {:ok, Map.merge(route, %{target: target, node: node, form: form, operations: ops})}
    else
      {:error, %Error{}} = error -> error
      false -> invalid()
      true -> {:error, Error.new(:unsupported_content_type)}
      _ -> {:error, Error.new(:unsupported_operation)}
    end
  end

  defp bind(_, _), do: invalid()

  defp matches?(form, doc, href, ops) do
    raw = form["href"]
    url = if URI.parse(raw).scheme, do: raw, else: URI.merge(doc["base"], raw) |> URI.to_string()

    href == url and not String.contains?(raw, ["{", "}"]) and
      Enum.sort(List.wrap(form["op"])) == Enum.map(ops, &Atom.to_string/1)
  end

  defp address(href, ns) do
    with %URI{scheme: "opc.tcp", host: host, userinfo: nil, fragment: nil, query: "id=" <> encoded} =
           uri <- URI.parse(href),
         true <- is_binary(host) and host != "" and (uri.port || 4840) in 1..65_535,
         text <- URI.decode(encoded),
         true <- URI.encode_www_form(text) == encoded,
         {:ok, node} <- Address.new(text),
         true <- known?(node, ns) do
      {:ok, URI.to_string(%{uri | query: nil, port: uri.port || 4840}), node}
    else
      _ -> {:error, Error.new(:invalid_form_address)}
    end
  end

  defp namespaces?(ns) when is_map(ns) and not is_struct(ns) and map_size(ns) <= 32 do
    length(Enum.uniq(Map.values(ns))) == map_size(ns) and
      Enum.all?(ns, fn {index, uri} ->
        index in 1..65_535 and is_binary(uri) and
          byte_size(uri) in 1..512 and String.valid?(uri) and URI.parse(uri).scheme != nil
      end)
  end

  defp namespaces?(_), do: false
  defp known?(%Address{namespace: id}, ns), do: id == 0 or Map.has_key?(ns, id)

  defp signature(%{kind: :event}, _), do: :ok

  defp signature(r, aff) do
    with [text] <- aff["uav:componentOf"],
         true <- is_binary(text) and text === r.object_id,
         {:ok, owner} <- Address.new(text),
         true <- known?(owner, r.namespaces),
         true <- arguments?(r.inputs, aff["input"]) and arguments?(r.outputs, aff["output"]) do
      :ok
    else
      _ -> invalid()
    end
  end

  defp arguments?([], nil), do: true

  defp arguments?(pairs, %{"type" => "object", "properties" => props} = schema)
       when length(pairs) in 1..16 and map_size(props) == length(pairs) do
    names = Enum.map(pairs, &elem(&1, 0)) |> Enum.sort()

    names == Enum.sort(Map.keys(props)) and names == Enum.sort(schema["required"] || []) and
      Enum.all?(pairs, fn {name, type} ->
        is_binary(name) and byte_size(name) in 1..64 and
          String.valid?(name) and Map.has_key?(@types, type) and props[name]["type"] == @types[type]
      end)
  end

  defp arguments?(_, _), do: false

  @doc false
  @spec verify(map(), map()) :: :ok | {:error, Error.t()}
  def verify(%{handle: %{namespace_array: ["http://opcfoundation.org/UA/" | _] = list}}, route)
      when length(list) <= 1024 do
    if Enum.uniq(list) == list and
         Enum.all?(route.namespaces, fn {i, uri} -> Enum.at(list, i) === uri end),
       do: :ok,
       else: {:error, Error.new(:target_mismatch)}
  end

  def verify(_, _), do: {:error, Error.new(:target_mismatch)}

  @doc false
  @spec input(list(), term()) :: {:ok, list()} | {:error, Error.t()}
  def input([], nil), do: {:ok, []}

  def input([_ | _] = pairs, values) when map_size(values) == length(pairs) do
    if Enum.all?(pairs, fn {name, type} -> scalar?(type, Map.get(values, name)) end) do
      {:ok,
       Enum.map(pairs, fn {name, type} ->
         %{type: type, array: false, value: Map.fetch!(values, name)}
       end)}
    else
      invalid()
    end
  end

  def input(_, _), do: invalid()

  @doc false
  @spec output(map(), term()) :: {:ok, map() | nil, map()} | {:error, Error.t()}
  def output(
        r,
        %{"status" => status, "input_argument_statuses" => statuses, "outputs" => outputs} = result
      )
      when map_size(result) == 3 and is_list(statuses) and is_list(outputs) and
             status in 0..0x3FFFFFFF do
    with true <-
           (statuses == [] or length(statuses) == length(r.inputs)) and
             Enum.all?(statuses, &(&1 in 0..0x3FFFFFFF)),
         true <- length(outputs) == length(r.outputs),
         true <- Enum.zip_with(r.outputs, outputs, &matches_output?/2) |> Enum.all?() do
      payload =
        if outputs != [],
          do: Map.new(Enum.zip(r.outputs, outputs), fn {{key, _}, v} -> {key, v["value"]} end)

      {:ok, payload, %{status: status, input_argument_statuses: statuses}}
    else
      _ -> malformed()
    end
  end

  def output(_, _), do: malformed()

  defp matches_output?({_, type}, %{"type" => type, "array" => false, "value" => v} = m)
       when map_size(m) == 3, do: scalar?(type, v)

  defp matches_output?(_, _), do: false

  defp scalar?("Boolean", v), do: is_boolean(v)
  defp scalar?("Int32", v), do: is_integer(v) and v in -2_147_483_648..2_147_483_647
  defp scalar?("UInt32", v), do: is_integer(v) and v in 0..4_294_967_295
  defp scalar?("Double", v), do: is_float(v)
  defp scalar?(_, _), do: false

  defp malformed, do: {:error, %{Error.new(:invalid_response) | effect: :unknown}}
  defp invalid, do: {:error, Error.new(:invalid_arguments)}
end
