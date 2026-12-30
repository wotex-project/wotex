defmodule WotexLabWorkbench.MixedSamples do
  @moduledoc "Bounded, per-generation sample admission for mixed-room Properties."

  alias Wotex.Lab.Adapters.MQTT.SampleAdmission
  alias Wotex.Lab.Error

  @max 9_007_199_254_740_991

  @doc "Creates an empty ledger. A restarted meter needs a new generation."
  @spec new(String.t(), String.t(), String.t()) :: map()
  def new(generation, thing, key) do
    {property, unit, transport} =
      case key do
        "meter" -> {"power", "W", :mqtt}
        "thermostat" -> {"temperature", "Cel", :http}
        "actuator" -> {"target", "Cel", :modbus}
      end

    %{
      generation: generation,
      thing: thing,
      property: property,
      unit: unit,
      transport: transport,
      samples: [],
      boot: nil,
      retired: false,
      gap: false
    }
  end

  @doc "Admits an explicit read or stream item with its own receipt time."
  @spec admit(map(), term(), :read | :stream, integer()) ::
          {:ok | :duplicate, map(), map()} | {:error, Error.t(), map()}
  def admit(ledger, value, mode, now) do
    case sample(ledger, value, mode, now) do
      {:ok, sample, boot} -> append(ledger, sample, boot, mode)
      {:error, code} -> reject(ledger, code)
    end
  end

  @doc "Returns newest-first samples with source age and continuity preserved."
  @spec view(map(), integer()) :: map()
  def view(ledger, now) do
    samples =
      Enum.map(ledger.samples, fn s ->
        Map.put(s, :fresh, (now - s.observed_at) in -100..30_000 and now >= s.received_at)
      end)

    %{samples: samples, gap: ledger.gap, retired: ledger.retired}
  end

  defp sample(%{retired: true}, _, _, _), do: {:error, :meter_restarted}

  defp sample(
         %{transport: :mqtt} = ledger,
         %{"watts" => watts, "sequence" => seq, "boot_id" => boot, "observed_at" => time} = raw,
         mode,
         now
       )
       when map_size(raw) == 4 and is_number(watts) and watts >= 0 and watts <= 100_000 and
              seq in 0..@max and time in 0..@max and is_binary(boot) and byte_size(boot) == 32 do
    with true <- Regex.match?(~r/\A[0-9a-f]{32}\z/, boot),
         {:ok, _} <-
           SampleAdmission.admit(watts,
             device_id: ledger.thing,
             thing_id: ledger.thing,
             affordance_name: "power",
             unit: "W",
             clock_uncertainty_ms: 100,
             max_age_ms: 30_000,
             boot_id: boot,
             sequence: seq,
             observed_at: time,
             received_at: now,
             retained: mode == :read
           ) do
      {:ok, point(ledger, watts, seq, time, now), boot}
    else
      {:error, %{code: code}} -> {:error, code}
      _ -> {:error, :invalid_sample}
    end
  end

  defp sample(%{transport: transport} = ledger, value, _, now)
       when is_number(value) and
              ((transport == :http and value >= -40 and value <= 125) or
                 (transport == :modbus and value >= 5 and value <= 35)) do
    seq =
      case ledger.samples do
        [] -> 1
        [last | _] -> last.sequence + 1
      end

    {:ok, point(ledger, value, seq, now, now), nil}
  end

  defp sample(_, _, _, _), do: {:error, :invalid_sample}

  defp point(ledger, value, seq, time, now) do
    Map.take(ledger, [:generation, :thing, :property, :unit, :transport])
    |> Map.merge(%{value: value, sequence: seq, observed_at: time, received_at: now})
  end

  defp append(ledger, next, boot, mode) do
    prev = List.first(ledger.samples)

    cond do
      ledger.boot != nil and boot != ledger.boot ->
        reject(%{ledger | retired: true}, :meter_restarted)

      duplicate?(prev, next) ->
        {:duplicate, prev, %{ledger | gap: mode != :read and ledger.gap}}

      prev != nil and next.sequence <= prev.sequence ->
        reject(ledger, :sample_conflict)

      true ->
        gap = ledger.gap or (prev != nil and next.sequence != prev.sequence + 1)
        point = Map.put(next, :gap_before, gap)

        {:ok, point,
         %{
           ledger
           | samples: [point | Enum.take(ledger.samples, 119)],
             boot: boot,
             gap: mode != :read and gap
         }}
    end
  end

  defp duplicate?(nil, _), do: false

  defp duplicate?(prev, next),
    do:
      next.sequence == prev.sequence and next.value === prev.value and
        next.observed_at == prev.observed_at

  defp reject(ledger, code),
    do: {:error, Error.new(code, :admission, "Room sample refused"), %{ledger | gap: true}}
end
