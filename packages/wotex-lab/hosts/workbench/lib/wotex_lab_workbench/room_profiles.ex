defmodule WotexLabWorkbench.RoomProfiles do
  @moduledoc "Closed, passive host configuration for explicitly selected room transports."

  alias Wotex.Lab.Error
  alias Wotex.ThingDescription

  alias WotexLabWorkbench.RoomProfiles.Routes

  @doc "Admits at most four distinct Modbus profiles without I/O or process startup."
  @spec new(term()) :: {:ok, map()} | {:error, Error.t()}
  def new(profiles), do: Routes.from_options(room_profiles: profiles)

  @doc "Validates all configured routes together without resolving credentials."
  @spec from_options(term()) :: {:ok, map()} | {:error, Error.t()}
  defdelegate from_options(opts), to: Routes

  @doc "Returns display-only choices; a busy endpoint remains unavailable to another room."
  @spec choices(map(), map(), pid() | nil) :: [map()]
  def choices(profiles, leases, room) do
    external =
      profiles
      |> Map.values()
      |> Enum.sort_by(& &1.id)
      |> Enum.map(fn profile ->
        %{
          id: profile.id,
          title: profile.title,
          available: available?(Map.get(leases, profile.id), room)
        }
      end)

    [%{id: "loopback", title: "Loopback room", available: true} | external]
  end

  @doc "Resolves only a configured profile id or the built-in loopback profile."
  @spec fetch(map(), term()) :: {:ok, :loopback | map()} | {:error, Error.t()}
  def fetch(_, "loopback"), do: {:ok, :loopback}

  def fetch(profiles, id) when is_binary(id) do
    case Map.fetch(profiles, id) do
      {:ok, profile} -> {:ok, profile}
      :error -> {:error, Error.new(:unknown_room_profile, :room, "Room profile is unavailable")}
    end
  end

  def fetch(_, _), do: invalid()

  @doc "Projects the backend-owned reference descriptions onto the admitted routes."
  @spec specs(:loopback | map(), [map()]) :: {:ok, [map()]} | {:error, term()}
  def specs(:loopback, specs), do: {:ok, specs}

  def specs(profile, specs) do
    result =
      Enum.reduce_while(specs, {:ok, []}, fn spec, {:ok, acc} ->
        case ThingDescription.from_map(document(profile, spec)) do
          {:ok, td} ->
            {:cont,
             {:ok,
              [
                Map.merge(spec, %{
                  td: td,
                  id: ThingDescription.id(td),
                  scheme: scheme(profile, spec.key),
                  state: %{}
                })
                | acc
              ]}}

          error ->
            {:halt, error}
        end
      end)

    case result do
      {:ok, values} -> {:ok, Enum.reverse(values)}
      error -> error
    end
  end

  defp available?(nil, _), do: true
  defp available?(%{room: room}, room), do: true
  defp available?(_, _), do: false

  defp scheme(%{http_ca: nil}, "thermostat"), do: "http"
  defp scheme(%{http_ca: _}, "thermostat"), do: "https"
  defp scheme(%{mqtt_ca: nil}, "meter"), do: "mqtt"
  defp scheme(%{mqtt_ca: _}, "meter"), do: "mqtts"
  defp scheme(_, _), do: "modbus+tcp"

  defp document(%{http_port: _} = profile, spec) do
    original = ThingDescription.to_map(spec.td)
    {name, min, max, forms} = mixed_forms(profile, spec.key)

    schema =
      Map.merge(original["properties"][name], %{
        "forms" => forms,
        "minimum" => min,
        "maximum" => max,
        "readOnly" => true
      })

    {security, definition} =
      if spec.key == "meter",
        do: {"broker", %{"scheme" => "basic", "in" => "header"}},
        else: {"none", %{"scheme" => "nosec"}}

    %{
      "@context" => Wotex.td_context_1_1(),
      "id" => "urn:wotex:lab:mixed:#{profile.id}:#{spec.key}",
      "title" => profile.title <> " · " <> String.capitalize(spec.key),
      "properties" => %{name => schema},
      "security" => [security],
      "securityDefinitions" => %{security => definition},
      "actions" => actions(profile, original, spec.key),
      "events" => %{}
    }
  end

  defp document(profile, spec) do
    original = ThingDescription.to_map(spec.td)

    property =
      case spec.key do
        "thermostat" -> {"temperature", "InputRegister", 1}
        "meter" -> {"power", "InputRegister", 3}
        "actuator" -> {"target", "HoldingRegister", 1}
      end

    {name, entity, address} = property

    operations =
      if spec.key == "actuator", do: ["readproperty", "writeproperty"], else: ["readproperty"]

    schema =
      original["properties"][name]
      |> Map.drop(["observable", "forms"])
      |> Map.put("forms", [form(profile, entity, address, operations)])

    original
    |> Map.put("id", "urn:wotex:lab:modbus:#{profile.id}:#{spec.key}")
    |> Map.put("title", profile.title <> " · " <> String.capitalize(spec.key))
    |> Map.put("security", ["none"])
    |> Map.put("securityDefinitions", %{"none" => %{"scheme" => "nosec"}})
    |> Map.put("properties", %{name => schema})
    |> Map.put("events", %{})
    |> Map.put("actions", actions(profile, original, spec.key))
  end

  defp mixed_forms(profile, "thermostat") do
    url =
      "#{scheme(profile, "thermostat")}://#{:inet.ntoa(profile.http_host)}:#{profile.http_port}/temperature"

    {"temperature", -40, 125,
     [
       %{"href" => url, "contentType" => "application/json", "op" => "readproperty"},
       %{
         "href" => url <> "/events",
         "contentType" => "application/json",
         "subprotocol" => "sse",
         "op" => ["observeproperty", "unobserveproperty"]
       }
     ]}
  end

  defp mixed_forms(profile, "meter") do
    base = %{
      "href" =>
        "#{scheme(profile, "meter")}://#{:inet.ntoa(profile.mqtt_host)}:#{profile.mqtt_port}",
      "contentType" => "application/json",
      "mqv:filter" => "lab/#{profile.id}/power",
      "mqv:qos" => 1
    }

    {"power", 0, 100_000,
     [
       Map.merge(base, %{"op" => "readproperty", "mqv:retain" => true}),
       Map.put(base, "op", ["observeproperty", "unobserveproperty"])
     ]}
  end

  defp mixed_forms(profile, "actuator"),
    do: {"target", 5, 35, [form(profile, "HoldingRegister", 1, ["readproperty"])]}

  defp actions(profile, original, "actuator") do
    action =
      original["actions"]["setTarget"]
      |> Map.put("forms", [
        form(profile, "HoldingRegister", 1, ["invokeaction"])
        |> Map.put("modv:function", "writeMultipleHoldingRegisters")
      ])

    %{"setTarget" => action}
  end

  defp actions(_, _, _), do: %{}

  defp form(profile, entity, address, operations),
    do: %{
      "href" =>
        "modbus+tcp://#{:inet.ntoa(profile.host)}:#{profile.port}/#{profile.unit_id}/#{address}?quantity=2",
      "op" => operations,
      "modv:entity" => entity,
      "modv:type" => "xsd:float"
    }

  defp invalid, do: {:error, Error.new(:invalid_room_profiles, :room, "Room profiles are invalid")}
end
