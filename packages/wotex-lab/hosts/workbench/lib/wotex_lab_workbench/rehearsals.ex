defmodule WotexLabWorkbench.Rehearsals do
  @moduledoc """
  Examples for one in-memory rehearsal. The host chooses simulated readings.
  Lab owns their interpretation and every decision in the resulting trace.
  """

  alias Wotex.Lab.Rehearsal

  @examples [
    {"combined", "Combined sensor"},
    {"split", "Separate sensors"},
    {"cover", "Blind position"},
    {"audio", "Media volume"},
    {"monitor", "Meter and climate"}
  ]

  @doc "Available examples in display order."
  @spec examples() :: [{String.t(), String.t()}]
  def examples, do: @examples

  @doc "Build an example from its initial observations, discarding the previous trace."
  @spec new(String.t()) :: {:ok, map()} | :error
  def new(id) do
    if List.keymember?(@examples, id, 0) do
      {description, fields, rule} = example(id)
      channels = Map.new(fields, &{&1.id, &1.channel})
      plan = %{channels: channels, rule: rule}

      baseline =
        for field <- fields, field.initial != nil do
          {:sample, field.id, 1, 1, 0, field.initial}
        end

      replay(%{id: id, description: description, plan: plan, fields: fields}, baseline)
    else
      :error
    end
  end

  @doc "Translate only a choice offered at the current step, then replay from the beginning."
  @spec choose(map(), term()) :: {:ok, map()} | :error
  def choose(session, "reset"), do: new(session.id)
  def choose(_, "example-" <> id) when byte_size(id) <= 16, do: new(id)

  def choose(session, choice) when is_binary(choice) and byte_size(choice) <= 64 do
    case Map.fetch(session.choices, choice) do
      {:ok, event} -> replay(session, List.insert_at(session.events, -1, event))
      :error -> :error
    end
  end

  def choose(_, _), do: :error

  defp replay(session, events) do
    {:ok, snapshot} = Rehearsal.play(session.plan, events)
    full = length(events) == 128
    choices = if full, do: %{}, else: choices(session.fields, snapshot)

    {:ok, Map.merge(session, %{events: events, snapshot: snapshot, choices: choices, full: full})}
  end

  defp choices(fields, state) do
    readings =
      for field <- fields,
          source = state.sources[field.channel.source],
          source.online,
          {key, _, value} <- field.samples do
        sequence = Map.get(state.readings[field.id] || %{}, :sequence, 0) + 1
        {key, {:sample, field.id, source.generation, sequence, state.now_ms, value}}
      end

    sources =
      for {id, source} <- state.sources,
          change <- [:disconnect, :replace],
          source.online or change == :replace do
        {"#{change}-#{id}", {change, id}}
      end

    clock = for ms <- [1, 5_000, 10_000, 16_000], do: {"advance-#{ms}", {:advance, ms}}
    Map.new(readings ++ sources ++ clock ++ decisions(state.pending))
  end

  defp decisions(%{stage: :review, ticket: ticket}) do
    [
      {"accept", {:approve, ticket, :accepted}},
      {"lose", {:approve, ticket, :unknown}},
      {"refuse", {:approve, ticket, :refused}},
      {"cancel", {:cancel, ticket}}
    ]
  end

  defp decisions(_), do: []

  defp example(layout) when layout in ["combined", "split"] do
    source = if layout == "combined", do: "sensor", else: "light-meter"

    {"Report motion below 20,000 mlx to review a lamp level of 65%. A manual press pauses proposals for 10 seconds.",
     [
       trigger("motion", "Motion", "sensor", "No motion", "Motion detected"),
       field("light", "Ambient light", source, {:integer, 0, 100_000_000, "mlx"}, 19_999, [
         {"Dim · 19,999 mlx", 19_999},
         {"Limit · 20,000 mlx", 20_000}
       ]),
       manual("Manual control"),
       level("level", "Lamp level", "lamp", 0, 65)
     ], rule("motion", [{"light", :lt, 20_000}], "set-level", "level", 65)}
  end

  defp example("cover") do
    {"Request a blind position of 40% with the window closed. Check the reported position after the attempt.",
     [
       trigger("request", "Position request", "switch", "Release switch", "Request position"),
       field("closed", "Window closed", "contact", :boolean, true, [
         {"Open window", false},
         {"Close window", true}
       ]),
       manual("Local control"),
       level("position", "Blind position", "drive", 80, 40)
     ], rule("request", [{"closed", :eq, true}], "set-position", "position", 40)}
  end

  defp example("audio") do
    {"Try a lower volume for quiet hours. Compare a player report with the simulated reply, or take manual control.",
     [
       trigger("quiet", "Quiet hours", "schedule", "End quiet hours", "Start quiet hours"),
       manual("Volume control"),
       level("volume", "Player volume", "player", 35, 10)
     ], rule("quiet", [], "set-volume", "volume", 10)}
  end

  defp example("monitor") do
    {"Watch the readings age or simulate an energy counter reset. This example only collects observations.",
     [
       quantity(
         "power",
         "Active power",
         "meter",
         {:integer, -30_000_000, 30_000_000, "mW"},
         0,
         420_000
       ),
       quantity("energy", "Cumulative energy", "meter", {:counter, 0, 10_000_000, "mWh"}, 1_200, 0),
       quantity(
         "temperature",
         "Temperature",
         "probe",
         {:integer, -50_000, 80_000, "m°C"},
         21_500,
         22_000
       ),
       quantity(
         "humidity",
         "Relative humidity",
         "probe",
         {:integer, 0, 1_000_000, "ppm"},
         450_000,
         510_000
       ),
       quantity(
         "charge",
         "Battery fraction",
         "probe",
         {:integer, 0, 1_000_000, "ppm"},
         700_000,
         150_000
       ),
       quantity(
         "voltage",
         "Battery voltage",
         "probe",
         {:integer, 0, 6_000_000, "µV"},
         3_000_000,
         2_500_000
       )
     ], nil}
  end

  defp rule(trigger, guards, action, feedback, desired) do
    %{
      trigger: trigger,
      guards: guards,
      action: action,
      feedback: feedback,
      desired: desired,
      manual: "manual",
      hold_ms: 10_000,
      timeout_ms: 5_000
    }
  end

  defp trigger(id, name, source, low, high),
    do: field(id, name, source, :boolean, false, [{low, false}, {high, true}])

  defp manual(label),
    do: field("manual", label, "remote", :boolean, nil, [{"Press button", true}])

  defp level(id, name, source, start, target) do
    field(id, name, source, {:integer, 0, 100, "%"}, start, [
      {"Report #{start}%", start},
      {"Report #{target}%", target}
    ])
  end

  defp quantity(id, name, source, {kind, min, max, unit}, start, next) do
    domain = {kind, min, max, ascii(unit)}
    field(id, name, source, domain, start, [{"#{start} #{unit}", start}, {"#{next} #{unit}", next}])
  end

  defp ascii("m°C"), do: "mdegC"
  defp ascii("µV"), do: "uV"
  defp ascii(unit), do: unit

  defp field(id, name, source, domain, initial, samples) do
    %{
      id: id,
      name: name,
      channel: %{source: source, domain: domain, max_age_ms: 15_000},
      initial: initial,
      samples:
        Enum.with_index(samples, fn {label, value}, i -> {"sample-#{id}-#{i}", label, value} end)
    }
  end
end
