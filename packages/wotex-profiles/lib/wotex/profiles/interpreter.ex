defmodule Wotex.Profiles.Interpreter do
  @moduledoc """
  Turns a raw value from a device into a typed one.

  `project/3` takes a compiled profile and a report with a raw value, its source, times and
  quality. It returns a map checked by `Wotex.Profiles.Proposal`. Use `project_many/3` for
  several reports against the same profile.

  It is called a proposal because your application decides whether to accept it. This module does
  not know whether the source can be trusted or the value is too old.
  """

  alias Wotex.Profiles.{
    Arithmetic,
    Error,
    Grammar,
    Instance,
    Limits,
    Projection,
    Proposal,
    Report
  }

  @identity %{"scale_n" => "1", "scale_d" => "1", "offset_n" => "0", "offset_d" => "1"}
  @provenance ~w(channel_id quality quality_reason continuity source_ref source_epoch sequence source_time receipt_time profile_sha256)

  @doc """
  Interprets one report. A changed capture or a conversion that would require rounding fails.
  """
  @spec project(term(), term(), term()) :: {:ok, map()} | {:error, Error.t()}
  def project(projection, report, limits) do
    with {:ok, limits} <- Limits.new(limits),
         {:ok, basis} <- prepare(projection, limits) do
      interpret(basis, report)
    end
  end

  @doc """
  Interprets an ordered, nonempty list of reports from one compiled profile.

  Each report gets the same checks as in `project/3`. Repeated channels
  keep their order and their own source, time and quality. The projection
  is checked once for this call and is never cached.

  At most `max_channels` reports can be supplied. The complete input
  and output lists must each fit the supplied limits. If any report
  fails, you get one error with its zero-based position under `/reports`
  and no proposals. A reading marked missing can still yield a proposal
  with a null value.
  """
  @spec project_many(term(), term(), term()) :: {:ok, nonempty_list(map())} | {:error, Error.t()}
  def project_many(projection, reports, limits) do
    with {:ok, limits} <- Limits.new(limits),
         :ok <- check_count(reports, limits.data["max_channels"]),
         :ok <- envelope(reports, limits, "/reports"),
         {:ok, basis} <- prepare(projection, limits),
         {:ok, proposals} <- interpret_all(reports, basis, 0, []),
         :ok <- envelope(proposals, limits, "/proposals") do
      {:ok, proposals}
    end
  end

  defp check_count([_ | tail], limit), do: remaining(tail, limit - 1)
  defp check_count(_, _), do: Error.refusal(:invalid_input, "/reports")

  defp remaining([], _), do: :ok
  defp remaining([_ | _], 0), do: Error.refusal(:input_limit, "/reports")
  defp remaining([_ | tail], n), do: remaining(tail, n - 1)
  defp remaining(_, _), do: Error.refusal(:invalid_input, "/reports")

  defp envelope(list, limits, path) do
    case Grammar.admit(list, limits) do
      {:ok, _, _} -> :ok
      {:error, error} -> Error.refusal(error.code, path)
    end
  end

  defp prepare(projection, limits) do
    with {:ok, data} <- Projection.to_map(projection, limits),
         {:ok, binding} <-
           selected_binding(projection.inputs["closure"]["bindings"], data["binding"]) do
      plans = Map.new(data["channel_plans"], &{&1["channel_id"], &1})
      {:ok, %{data: data, binding: binding, plans: plans, limits: limits}}
    end
  end

  # Projection.to_map/2 just recompiled these immutable inputs. It checked
  # every installed binding and checked the selected one against the capture.
  # Only the matching registration map from this call is usable here.
  defp selected_binding(bindings, %{"id" => id, "version" => version, "sha256" => digest}) do
    case Enum.find(
           bindings,
           &match?(%{"id" => ^id, "version" => ^version, "sha256" => ^digest}, &1)
         ) do
      nil -> Error.refusal(:invalid_input, "/binding")
      binding -> {:ok, binding}
    end
  end

  defp interpret_all([], _, _, proposals), do: {:ok, Enum.reverse(proposals)}

  defp interpret_all([report | tail], basis, index, proposals) do
    case interpret(basis, report) do
      {:ok, proposal} -> interpret_all(tail, basis, index + 1, [proposal | proposals])
      {:error, error} -> Error.refusal(error.code, "/reports/#{index}" <> suffix(error.path))
    end
  end

  defp suffix("/report/" <> field), do: "/" <> field
  defp suffix(_), do: ""

  defp interpret(%{data: data, binding: binding, plans: plans, limits: limits}, report) do
    with {:ok, report} <- Report.header(report, limits),
         :ok <- basis(data, report),
         {:ok, value} <- value(report["value"]),
         {:ok, plan} <- plan(plans, report["channel_id"]),
         {:ok, normalized, quality, reason, interpretation} <-
           normalize(plan, binding, value, report, limits),
         output =
           Map.take(report, @provenance)
           |> Map.merge(%{
             "affordance" => plan["affordance"],
             "semantic" => plan["semantic"],
             "unit" => plan["definition"]["unit"],
             "normalized_value" => normalized,
             "quality" => quality,
             "quality_reason" => reason,
             "closure_sha256" => data["closure_sha256"],
             "capture_digest" => data["capture_digest"],
             "compiler_ref" => data["compiler_ref"],
             "interpretation" => interpretation
           }),
         {:ok, _} <- Proposal.new(output, limits) do
      {:ok, output}
    end
  end

  defp basis(data, report) do
    if Enum.all?(~w(profile_sha256 binding capture_epoch), &(data[&1] == report[&1])),
      do: :ok,
      else: Error.refusal(:stale_basis, "/report")
  end

  defp value(value) do
    case Wotex.Runtime.Codec.Value.validate(value) do
      {:ok, _} = success -> success
      _ -> Error.refusal(:invalid_input, "/report/value")
    end
  end

  defp plan(plans, channel_id) do
    case Map.get(plans, channel_id) do
      %{"disposition" => "supported"} = plan -> {:ok, plan}
      _ -> Error.refusal(:unsupported_semantics, "/report/channel_id")
    end
  end

  defp normalize(_, _, _, %{"quality" => quality, "quality_reason" => reason}, _)
       when quality != "usable",
       do: {:ok, %{"type" => "null"}, quality, reason, "unconverted"}

  defp normalize(plan, binding, value, _, limits) do
    with :ok <- Instance.c02(value, binding["raw_value_schema"], limits, "/report/value") do
      if value in plan["invalid_values"] do
        {:ok, %{"type" => "null"}, "invalid", "profile_sentinel", "unconverted"}
      else
        converted(plan, value, limits)
      end
    end
  end

  defp converted(plan, value, limits) do
    with {:ok, normalized} <- convert(value, plan["conversion"], limits),
         :ok <-
           Instance.c02(normalized, plan["definition"]["value_schema"], limits, "/report/value") do
      interpretation = if plan["conversion"] == nil, do: "unconverted", else: "profile_declared"
      {:ok, normalized, "usable", nil, interpretation}
    end
  end

  defp convert(value, nil, _), do: {:ok, value}

  defp convert(value, %{"kind" => "affine"} = conversion, limits),
    do: Arithmetic.coordinates(value, conversion, @identity, limits)

  defp convert(value, %{"kind" => "table", "entries" => entries}, _) do
    case Enum.find(entries, &(&1["source"] == value)) do
      nil -> Error.refusal(:unsupported_semantics, "/report/value")
      entry -> {:ok, entry["target"]}
    end
  end
end
