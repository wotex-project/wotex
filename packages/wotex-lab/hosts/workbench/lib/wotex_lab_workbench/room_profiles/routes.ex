defmodule WotexLabWorkbench.RoomProfiles.Routes do
  @moduledoc "Admits Workbench routes before any peer or credential lookup."

  alias Wotex.Lab.Error

  @loopback {127, 0, 0, 1}
  @enabled Application.compile_env(:wotex_lab_workbench, :routed_room_clients, false)
  @budget 4

  @doc "Validates the shared room limit and all endpoint pairs, including those within a room."
  @spec from_options(term()) :: {:ok, map()} | {:error, Error.t()}
  def from_options(opts) do
    with true <- Keyword.keyword?(opts),
         keys <- Keyword.keys(opts),
         true <- Enum.uniq(keys) == keys,
         routed <- Keyword.get(opts, :routed_rooms, []),
         true <- routed == [] or @enabled,
         lookup <- Keyword.get(opts, :mixed_credentials),
         {:ok, rooms} <- add(%{}, Keyword.get(opts, :room_profiles, []), &modbus/1),
         {:ok, rooms} <- add(rooms, Keyword.get(opts, :mixed_rooms, []), &mixed(&1, lookup)),
         {:ok, rooms} <- add(rooms, routed, &route(&1, lookup)),
         endpoints <- Enum.flat_map(Map.values(rooms), &endpoints/1),
         true <- Enum.uniq(endpoints) == endpoints do
      {:ok, rooms}
    else
      _ -> {:error, Error.new(:invalid_room_profiles, :room, "Room profiles are invalid")}
    end
  end

  defp add(rooms, [], _), do: {:ok, rooms}

  defp add(rooms, [entry | rest], build) when map_size(rooms) < @budget do
    with {:ok, room} <- build.(entry),
         false <- Map.has_key?(rooms, room.id) do
      add(Map.put(rooms, room.id, room), rest, build)
    else
      _ -> :error
    end
  end

  defp add(_, _, _), do: :error

  defp modbus(%{id: id, title: title, unit_id: unit, host: ip, port: port} = room)
       when map_size(room) == 5 and not is_struct(room) and
              unit in 1..247 and port in 1..65_535 do
    if ipv4?(ip) and valid_id?(id) and valid_title?(title),
      do: {:ok, room},
      else: :error
  end

  defp modbus(_), do: :error

  defp valid_id?(id),
    do:
      is_binary(id) and byte_size(id) in 1..32 and id != "loopback" and
        Regex.match?(~r/\A[a-z][a-z0-9-]*\z/, id)

  defp valid_title?(title),
    do:
      is_binary(title) and byte_size(title) in 1..64 and
        printable?(title) and String.trim(title) != ""

  defp mixed(
         %{
           id: id,
           title: title,
           unit_id: unit_id,
           http_port: sensor_port,
           mqtt_port: meter_port,
           modbus_port: target_port
         } = room,
         lookup
       )
       when map_size(room) == 6 and not is_struct(room) do
    route(
      %{
        id: id,
        title: title,
        unit_id: unit_id,
        thermostat: {:http, @loopback, sensor_port},
        meter: {:mqtt, @loopback, meter_port},
        actuator: {:isolated_tcp, @loopback, target_port}
      },
      lookup
    )
  end

  defp mixed(_, _), do: :error

  defp route(
         %{
           id: id,
           title: title,
           unit_id: unit,
           thermostat: thermostat,
           meter: meter,
           actuator: {:isolated_tcp, ip, port}
         } = room,
         lookup
       )
       when map_size(room) == 6 and not is_struct(room) and is_function(lookup, 1) do
    with true <- isolated?(ip),
         {:ok, base} <- modbus(%{id: id, title: title, unit_id: unit, host: ip, port: port}),
         {:ok, sensor, http_port, http_ca} <- peer(thermostat, :http, :https),
         {:ok, broker, mqtt_port, mqtt_ca} <- peer(meter, :mqtt, :mqtts) do
      {:ok,
       Map.merge(base, %{
         http_host: sensor,
         http_port: http_port,
         http_ca: http_ca,
         mqtt_host: broker,
         mqtt_port: mqtt_port,
         mqtt_ca: mqtt_ca,
         lookup: lookup
       })}
    else
      _ -> :error
    end
  end

  defp route(_, _), do: :error

  defp peer({plain, @loopback, port}, plain, _) when port in 1..65_535,
    do: {:ok, @loopback, port, nil}

  defp peer({secure, ip, port, "/" <> rest = ca}, _, secure)
       when port in 1..65_535 and byte_size(ca) in 1..1_024 do
    if isolated?(ip) and printable?(ca) and
         Enum.all?(String.split(rest, "/"), &(&1 not in ["", ".", ".."])),
       do: {:ok, ip, port, ca},
       else: :error
  end

  defp peer(_, _, _), do: :error

  defp printable?(value), do: String.valid?(value) and not Regex.match?(~r/\p{Cc}/u, value)

  defp ipv4?({a, b, c, d}), do: a in 0..255 and b in 0..255 and c in 0..255 and d in 0..255
  defp ipv4?(_), do: false

  defp isolated?(@loopback), do: true
  defp isolated?({10, _, _, _} = ip), do: ipv4?(ip)
  defp isolated?({172, b, _, _} = ip) when b in 16..31, do: ipv4?(ip)
  defp isolated?({192, 168, _, _} = ip), do: ipv4?(ip)
  defp isolated?(_), do: false

  defp endpoints(%{http_port: _} = p),
    do: [{p.http_host, p.http_port}, {p.mqtt_host, p.mqtt_port}, {p.host, p.port}]

  defp endpoints(p), do: [{p.host, p.port}]
end
