defmodule Wotex.Routines.Fact do
  @moduledoc """
  Holds one value from a sensor or service, with where and when it came from.

  `new/2` checks a complete map. Nothing is guessed: if the source did not give a time, you
  say so with `nil`.

  ## Times

  | Member | Meaning |
  | --- | --- |
  | `"receipt_epoch"`, `"receipt_ms"`, `"expires_ms"` | When you received it and when it is too old, on your elapsed clock |
  | `"received_at"` | The date and time of receipt, or `nil` if you do not know it |
  | Source time | Only trusted together with its clock and uncertainty |

  Only the elapsed clock decides whether a fact is too old. A date never makes it valid for
  longer.

  Dates must be in the years 0000 to 9999 and exact to the microsecond. More digits are
  accepted only if they are zero; otherwise the error is `:invalid_timestamp`.

  ## Quality

  A value of `nil` cannot be `"usable"`. A value that is not usable is unknown, not zero or
  false. A fact that was calculated from others names each of them and expires with the
  first.

  For a value from a device profile, `"profile_digest"` is the digest of that profile. Use
  `Wotex.Routines.Input.binding_basis/3` to connect it to the program.

  A valid fact has the right form. It does not prove that the source can be trusted.
  """

  alias Wotex.Routines.{Error, Limits, Unit, Validation}

  @fields ~w(id thing_id affordance_type affordance_name value unit quality source_class source_id source_epoch
    sequence source_time source_time_trust source_time_basis source_uncertainty_ms received_at receipt_epoch receipt_ms profile_digest replay continuity
    expires_ms derivation_digest contributors)
  @enforce_keys [:data]
  defstruct [:data]
  @type t :: %__MODULE__{data: map()}

  @doc """
  Checks a fact. It does not say whether the source can be trusted or the value is still fresh.
  """
  @spec new(term(), Limits.t()) :: {:ok, t()} | {:error, Error.t()}
  def new(input, limits) do
    with {:ok, data, limits} <- Validation.admit(input, limits, __MODULE__),
         :ok <- Validation.fields(data, @fields),
         :ok <-
           Validation.each(
             ~w(id affordance_name source_id source_epoch receipt_epoch),
             &Validation.text(data[&1], "/" <> &1)
           ),
         :ok <- Validation.iri(data["thing_id"], "/thing_id"),
         :ok <- Validation.choice(data["affordance_type"], ~w(property event), "/affordance_type"),
         :ok <- Validation.choice(data["quality"], ~w(usable stale invalid unknown), "/quality"),
         :ok <-
           Validation.choice(
             data["source_class"],
             ~w(device_report derived_report protocol_response),
             "/source_class"
           ),
         :ok <- Validation.choice(data["replay"], ~w(fresh retained replayed), "/replay"),
         :ok <- Validation.choice(data["continuity"], ~w(continuous baseline lost), "/continuity"),
         :ok <-
           Validation.each(
             ~w(sequence receipt_ms expires_ms),
             &Validation.integer(data[&1], limits, "/" <> &1, 0)
           ),
         :ok <- Validation.digest(data["profile_digest"], "/profile_digest"),
         :ok <- unit_value(data["unit"], data["value"], data["quality"], limits),
         :ok <- null_quality(data),
         {:ok, source_time} <- source_time(data["source_time"]),
         :ok <- source_clock(data, limits),
         {:ok, received_at} <- received_at(data["received_at"]),
         :ok <- expiry(data),
         :ok <- derivation(data, limits) do
      normalized =
        data
        |> Map.put("source_time", source_time)
        |> Map.put("received_at", received_at)

      {:ok, %__MODULE__{data: normalized}}
    end
  end

  @doc "Checks the fact again and returns it as a map."
  @spec to_map(term(), Limits.t()) :: {:ok, map()} | {:error, Error.t()}
  def to_map(value, limits) do
    with {:ok, value} <- new(value, limits), do: {:ok, value.data}
  end

  defp unit_value(nil, _, _, _), do: :ok

  defp unit_value(unit, value, quality, limits) do
    with {:ok, unit} <- Unit.new(unit, limits) do
      if is_nil(value) or quality != "usable" do
        :ok
      else
        case Unit.convert(value, unit, unit, limits) do
          {:ok, _} -> :ok
          error -> error
        end
      end
    end
  end

  defp null_quality(%{"value" => nil, "quality" => "usable"}),
    do: Error.refusal(:invalid_quality, "/quality")

  defp null_quality(_), do: :ok

  defp source_time(nil), do: {:ok, nil}
  defp source_time(time), do: Validation.timestamp(time, "/source_time")

  defp received_at(nil), do: {:ok, nil}
  defp received_at(time), do: Validation.timestamp(time, "/received_at")

  defp source_clock(data, limits) do
    with :ok <-
           Validation.choice(
             data["source_time_trust"],
             ~w(trusted untrusted unknown),
             "/source_time_trust"
           ),
         :ok <- optional_digest(data["source_time_basis"]),
         :ok <- optional_uncertainty(data["source_uncertainty_ms"], limits) do
      if data["source_time_trust"] != "trusted" or
           (data["source_time"] != nil and data["source_time_basis"] != nil and
              data["source_uncertainty_ms"] != nil),
         do: :ok,
         else: Error.refusal(:missing_clock_basis, "/source_time_trust")
    end
  end

  defp optional_digest(nil), do: :ok
  defp optional_digest(value), do: Validation.digest(value, "/source_time_basis")
  defp optional_uncertainty(nil, _), do: :ok

  defp optional_uncertainty(value, limits),
    do: Validation.integer(value, limits, "/source_uncertainty_ms", 0)

  defp expiry(data) do
    if data["expires_ms"] >= data["receipt_ms"],
      do: :ok,
      else: Error.refusal(:invalid_expiry, "/expires_ms")
  end

  defp derivation(%{"derivation_digest" => nil, "contributors" => [], "source_class" => source}, _)
       when source in ["device_report", "protocol_response"], do: :ok

  defp derivation(data, limits) do
    with :ok <- Validation.choice(data["source_class"], ["derived_report"], "/source_class"),
         :ok <- Validation.digest(data["derivation_digest"], "/derivation_digest"),
         contributors when is_list(contributors) and contributors != [] <- data["contributors"],
         :ok <- Validation.each(contributors, &contributor(&1, data, limits)),
         ids = Enum.map(contributors, & &1["fact_id"]),
         true <- length(Enum.uniq(ids)) == length(ids) do
      :ok
    else
      false -> Error.refusal(:duplicate_identity, "/contributors")
      {:error, _} = error -> error
      _ -> Error.refusal(:invalid_derivation, "/contributors")
    end
  end

  defp contributor(data, fact, limits) do
    with :ok <-
           Validation.fields(
             data,
             ~w(fact_id source_id source_epoch sequence receipt_epoch expires_ms),
             [],
             "/contributors"
           ),
         :ok <-
           Validation.each(
             ~w(fact_id source_id source_epoch receipt_epoch),
             &Validation.text(data[&1], "/contributors/" <> &1)
           ),
         :ok <-
           Validation.each(
             ~w(sequence expires_ms),
             &Validation.integer(data[&1], limits, "/contributors/" <> &1, 0)
           ) do
      if data["receipt_epoch"] == fact["receipt_epoch"] and data["expires_ms"] >= fact["expires_ms"],
        do: :ok,
        else: Error.refusal(:invalid_derivation_basis, "/contributors")
    end
  end
end
