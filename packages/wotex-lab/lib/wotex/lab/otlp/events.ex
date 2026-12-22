defmodule Wotex.Lab.Otlp.Events do
  @moduledoc """
  Turns telemetry events of the Lab into spans and log lines.

  Each `:stop` or `:exception` event becomes one span with the name `component.operation`. An exception also gives a log line.

  Only these attributes are sent: component, operation, class of the result, profile and kind of exception. IDs, values and
  error texts are left out, so that private data cannot leak. Spans have no parent, so you see separate operations and not a
  complete trace.
  """

  alias Wotex.Lab.Metrics.Catalogue
  alias Wotex.Lab.Otlp.Encoder
  alias Wotex.Lab.Telemetry

  @components Telemetry.components()
  @operations Telemetry.operations()

  @typedoc "The time and IDs, which the exporter gives."
  @type context :: %{
          end_ns: non_neg_integer(),
          trace_id: <<_::128>>,
          span_id: <<_::64>>
        }

  @doc "The telemetry events that are used."
  @spec events() :: [[atom()]]
  def events do
    for component <- @components, operation <- @operations, kind <- [:stop, :exception] do
      [:wotex, :lab, component, operation, kind]
    end
  end

  @doc "Projects one closing event into a span and, for an exception, a log record."
  @spec project([atom()], map(), map(), context()) ::
          {:ok, Encoder.span(), Encoder.log() | nil} | :ignore
  def project(
        [:wotex, :lab, component, operation, kind] = event,
        %{duration: duration},
        metadata,
        %{end_ns: end_ns, trace_id: <<_::128>> = trace_id, span_id: <<_::64>> = span_id}
      )
      when component in @components and operation in @operations and
             kind in [:stop, :exception] and is_integer(duration) and duration >= 0 and
             is_map(metadata) and is_integer(end_ns) and end_ns >= 0 do
    outcome =
      if kind == :exception,
        do: :exception,
        else: Catalogue.dimension_value(:outcome_class, event, metadata, %{})

    base = [
      {"wotex.lab.component", Atom.to_string(component)},
      {"wotex.lab.operation", Atom.to_string(operation)},
      {"wotex.lab.outcome_class", Atom.to_string(outcome)},
      {"wotex.lab.profile",
       Atom.to_string(Catalogue.dimension_value(:profile, event, metadata, %{}))}
    ]

    kind_attributes =
      if kind == :exception,
        do: [
          {"wotex.lab.kind", Atom.to_string(Catalogue.dimension_value(:kind, event, metadata, %{}))}
        ],
        else: []

    attributes = base ++ kind_attributes

    span = %{
      trace_id: trace_id,
      span_id: span_id,
      name: "#{component}.#{operation}",
      start_ns: max(end_ns - System.convert_time_unit(duration, :native, :nanosecond), 0),
      end_ns: end_ns,
      attributes: attributes,
      status: if(outcome == :ok, do: :ok, else: :error)
    }

    {:ok, span, log(kind, end_ns, attributes)}
  end

  def project(_, _, _, _), do: :ignore

  defp log(:stop, _, _), do: nil

  defp log(:exception, time_ns, attributes) do
    %{
      time_ns: time_ns,
      observed_ns: time_ns,
      severity: :error,
      body: "wotex.lab span exception",
      event_name: "wotex.lab.span.exception",
      attributes: attributes
    }
  end
end
