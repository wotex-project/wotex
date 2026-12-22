defmodule Wotex.Zigbee.ZCL.Configuration do
  @moduledoc """
  Writes attributes and sets how often a device reports.

  | Function | Command |
  | --- | --- |
  | `write_attributes/4` | Write one or more attributes |
  | `configure_reporting/4` | Set the shortest and longest time between reports |
  | `read_reporting/4` | Read these settings |
  | `observe/5` | Check whether an event is the answer, and read it |

  The first three only create the message. Put its payload in a `Wotex.Zigbee.DataRequest` to
  send it. To receive the reports, the device usually also needs a binding; see
  `Wotex.Zigbee.Binding`.

  ## Reading the answer

  `observe/5` compares the sender, endpoints, cluster, direction, manufacturer and sequence
  number. An answer has a result for each attribute. Look at each of them: a general
  "success" (Default Response) does not say that every attribute was accepted.

  A device that reports success says that it accepted the setting. It does not prove an
  effect in the real world.

  Sequence numbers are only one byte. If you use one again too early, an old answer can look
  like the new one. Use a new number for each request and stop waiting after some time.

  ## Limits

  A message has at most 32 different attributes and 128 bytes. Values are the simple types
  and short strings of `Wotex.Zigbee.ZCL.Value`. Times are in seconds. Check yourself what
  the cluster allows and what the battery can handle.
  """

  alias Wotex.Zigbee.{DataRequest, Error, Event, Routes}
  alias Wotex.Zigbee.ZCL.Configuration.{Codec, Request}

  @event_fields Map.keys(%Event{kind: nil, subsystem: nil, id: nil, payload: nil})

  @type response :: %{
          optional(:original_command) => byte(),
          optional(:status) => :success | {:error, byte()},
          command:
            :write_response | :configure_response | :read_reporting_response | :default_response,
          direction: Wotex.Zigbee.ZCL.direction(),
          manufacturer: non_neg_integer() | nil,
          sequence: byte(),
          aggregate: :all_success | :errors | :records | :default,
          records: [map()],
          raw: binary()
        }
  @type observation :: %{
          outcome: :reported_success | :partial | :unconfirmed,
          records: [map()],
          issues: [atom()],
          response: response(),
          event: Event.t(),
          correlation_id: binary()
        }

  @doc """
  Makes a request to write attributes.

  Each has `id`, `type` and `value`, and `full_range` if the attribute uses all numbers. An ID may be in it once.
  """
  @spec write_attributes([map()], byte(), Wotex.Zigbee.ZCL.direction(), non_neg_integer() | nil) ::
          {:ok, Request.t()} | {:error, Error.t()}
  def write_attributes(records, sequence, direction, manufacturer \\ nil),
    do: build(:write_attributes, records, sequence, direction, manufacturer)

  @doc """
  Makes a request to set up reporting.

  | Record | Fields |
  | --- | --- |
  | `:send`: the device sends reports | `id`, `report_direction`, `type`, `min_interval_s`, `max_interval_s`; for numbers also `change` |
  | `:receive`: the device expects reports | `id`, `report_direction`, `timeout_s` |

  The device reports after a change of at least `change`, but not more often than the minimum. It always reports after the maximum.

  | Special value | Meaning |
  | --- | --- |
  | Minimum 0 | No minimum |
  | Maximum 0 | Only after a change |
  | Maximum `0xFFFF` | No reports. `change` must be 0 |
  | Minimum `0xFFFF` and maximum 0 | The defaults of the device. `change` must be 0 |
  | Timeout 0 | No timeout |

  A device needs a binding to know where to send its reports.
  """
  @spec configure_reporting(
          [map()],
          byte(),
          Wotex.Zigbee.ZCL.direction(),
          non_neg_integer() | nil
        ) ::
          {:ok, Request.t()} | {:error, Error.t()}
  def configure_reporting(records, sequence, direction, manufacturer \\ nil),
    do: build(:configure_reporting, records, sequence, direction, manufacturer)

  @doc "Writes a request to read how reporting is set up. Each attribute may be in it once."
  @spec read_reporting([map()], byte(), Wotex.Zigbee.ZCL.direction(), non_neg_integer() | nil) ::
          {:ok, Request.t()} | {:error, Error.t()}
  def read_reporting(records, sequence, direction, manufacturer \\ nil),
    do: build(:read_reporting, records, sequence, direction, manufacturer)

  @doc "Checks a request again, with its bytes."
  @spec valid_request?(term()) :: boolean()
  def valid_request?(%Request{} = request) do
    fields = [:command, :sequence, :direction, :manufacturer, :records, :payload]

    if map_size(request) == 7 and Enum.all?(fields, &Map.has_key?(request, &1)) do
      case build(
             request.command,
             request.records,
             request.sequence,
             request.direction,
             request.manufacturer
           ) do
        {:ok, canonical} -> canonical == request
        _ -> false
      end
    else
      false
    end
  end

  def valid_request?(_), do: false

  @doc """
  Reads the answer to a request to write or set up reporting.

  A device can answer with one success for everything, or list only what failed. The order and double records are kept. If a type
  is not known, the rest of the message is in `:raw`. To combine it with your request, use the function for the event.
  """
  @spec decode_response(binary(), pos_integer()) :: {:ok, response()} | {:error, Error.t()}
  def decode_response(bytes, max_records \\ 32), do: Codec.decode(bytes, max_records)

  @doc """
  Says for each attribute of your request what the device answered.

  The event must come from the right device and belong to the request. If the device lists only failures, the others succeeded, but
  only if the list has no double or unknown attributes. Otherwise they stay unconfirmed, as after a Default Response.
  """
  @spec observe(Request.t(), DataRequest.t(), Routes.t(), Event.t(), integer()) ::
          {:ok, observation()} | {:error, Error.t()}
  def observe(request, af_request, routes, %Event{} = event, now) do
    with true <-
           valid_request?(request) and DataRequest.valid?(af_request) and complete_event?(event),
         true <- request.payload == af_request.data,
         {:ok, source} <- Routes.resolve(routes, event, now),
         true <- source_matches?(source.entry, af_request, event),
         {:ok, response} <- decode_response(event.payload),
         true <- header_matches?(request, response) do
      {records, issues} = outcomes(request, response)
      outcome = outcome(records, issues)

      {:ok,
       %{
         outcome: outcome,
         records: records,
         issues: issues,
         response: response,
         event: event,
         correlation_id: af_request.correlation_id
       }}
    else
      false -> failure(:invalid_value)
      error -> error
    end
  end

  def observe(_, _, _, _, _), do: failure(:invalid_value)

  defp build(command, records, sequence, direction, manufacturer) do
    with {:ok, payload, canonical} <-
           Codec.encode(command, records, sequence, direction, manufacturer) do
      {:ok,
       %Request{
         command: command,
         records: canonical,
         sequence: sequence,
         direction: direction,
         manufacturer: manufacturer,
         payload: payload
       }}
    end
  end

  defp source_matches?(entry, request, event),
    do:
      event.kind == :af_incoming and event.subsystem == 4 and event.id == 0x81 and
        entry.peer_ieee == request.peer_ieee and
        event.source_address == request.route_address and
        event.source_endpoint == request.destination_endpoint and
        event.endpoint == request.source_endpoint and event.cluster == request.cluster

  defp complete_event?(event),
    do:
      map_size(event) == length(@event_fields) and
        Enum.all?(@event_fields, &Map.has_key?(event, &1))

  defp header_matches?(request, response) do
    expected = %{
      write_attributes: :write_response,
      configure_reporting: :configure_response,
      read_reporting: :read_reporting_response
    }

    wire_id = %{write_attributes: 2, configure_reporting: 6, read_reporting: 8}

    command_matches =
      response.command == expected[request.command] or
        (response.command == :default_response and
           response.original_command == wire_id[request.command])

    command_matches and response.sequence == request.sequence and
      response.manufacturer == request.manufacturer and
      response.direction != request.direction
  end

  defp outcomes(request, %{aggregate: :default}) do
    records = Enum.map(request.records, &row(&1, :unconfirmed, :default_response))
    {records, [:default_response]}
  end

  defp outcomes(request, response) do
    expected = Enum.map(request.records, &key(request.command, &1))
    actual = Enum.map(response.records, &key(request.command, &1))

    issues =
      []
      |> issue(length(actual) != length(Enum.uniq(actual)), :duplicate_record)
      |> issue(Enum.any?(actual, &(&1 not in expected)), :unexpected_record)

    rows = Enum.map(request.records, &record_outcome(request.command, &1, response, issues == []))

    issues =
      issues
      |> issue(Enum.any?(rows, &(&1.basis == :missing)), :missing_record)
      |> issue(Enum.any?(rows, &(&1.basis == :unsupported)), :unsupported_type)

    {rows, Enum.reverse(issues)}
  end

  defp record_outcome(command, record, response, clean) do
    matches = Enum.filter(response.records, &(key(command, &1) == key(command, record)))

    case {matches, response.aggregate, clean} do
      {[], :all_success, _} -> row(record, :success, :aggregate)
      {[], :errors, true} -> row(record, :success, :omitted_failure)
      {[], :errors, false} -> row(record, :unconfirmed, :ambiguous)
      {[], _, _} -> row(record, :unconfirmed, :missing)
      {[match], _, _} -> matched_row(record, match)
      {_, _, _} -> row(record, :unconfirmed, :ambiguous)
    end
  end

  defp matched_row(record, %{configuration: {:unsupported, _, _}} = match),
    do: row(record, :unconfirmed, :unsupported) |> Map.put(:configuration, match.configuration)

  defp matched_row(record, match),
    do:
      row(record, match.status, :record) |> Map.put(:configuration, Map.get(match, :configuration))

  defp row(record, status, basis), do: %{request: record, status: status, basis: basis}
  defp key(:write_attributes, record), do: record.id
  defp key(_, record), do: {record.report_direction, record.id}

  defp outcome(records, []) do
    if Enum.all?(records, &(&1.status == :success)), do: :reported_success, else: :partial
  end

  defp outcome(records, _) do
    if Enum.all?(records, &(&1.status == :unconfirmed)), do: :unconfirmed, else: :partial
  end

  defp issue(issues, true, issue), do: [issue | issues]
  defp issue(issues, false, _), do: issues
  defp failure(kind), do: {:error, %Error{kind: kind, operation: :zcl_configuration}}
end
