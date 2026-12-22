defmodule Wotex.Runtime.Telemetry do
  @moduledoc """
  The telemetry events of the Runtime.

  They contain names and IDs, but never credentials, values or error texts. Reasons and
  stacktraces of crashes are left out as well, because they can contain a password. You attach
  the handlers.

  | Event | Measurements | Metadata |
  | --- | --- | --- |
  | `[:wotex, :runtime, :request, :start]` | `system_time` | request identity |
  | `[:wotex, :runtime, :request, :stop]` | `duration` | request identity, `result` (`:ok` or `:error`), `code` |
  | `[:wotex, :runtime, :request, :exception]` | `duration` | request identity, `kind`, `code` |
  | `[:wotex, :runtime, :port, :exception]` | `system_time` | request identity, port `callback`, `kind`, `code` |
  | `[:wotex, :runtime, :subscription, :open]` | `system_time` | subscription identity |
  | `[:wotex, :runtime, :subscription, :close]` | `system_time` | subscription identity, normalized `outcome`, optional `code` |
  | `[:wotex, :runtime, :subscription, :deliver]` | `system_time` | subscription identity, `outcome` |
  | `[:wotex, :runtime, :subscription, :drop]` | `system_time`, `queue_length` | subscription identity |
  | `[:wotex, :runtime, :subscription, :status]` | `system_time` | subscription identity, `status` |

  Request identity is the operation, the type and name of the affordance, the request ID and the
  profile ID. Subscription identity has the subscription ID instead of the profile ID.
  """

  @doc false
  @spec span([atom()], map(), (-> {term(), map()})) :: term()
  def span(event, metadata, fun) when is_list(event) and is_map(metadata) do
    # `Enum.reverse(reversed_event, [phase])` is `event ++ [phase]`.
    reversed_event = Enum.reverse(event)
    started_at = System.monotonic_time()
    execute(Enum.reverse(reversed_event, [:start]), metadata)

    try do
      {result, stop_metadata} = fun.()

      execute(
        Enum.reverse(reversed_event, [:stop]),
        %{duration: System.monotonic_time() - started_at},
        stop_metadata
      )

      result
    catch
      kind, reason ->
        execute(
          Enum.reverse(reversed_event, [:exception]),
          %{duration: System.monotonic_time() - started_at},
          Map.merge(metadata, %{kind: kind, code: :request_exception})
        )

        :erlang.raise(kind, reason, __STACKTRACE__)
    end
  end

  @doc false
  @spec execute([atom()], map(), map()) :: :ok
  def execute(event, measurements \\ %{}, metadata) when is_list(event) do
    :telemetry.execute(
      [:wotex, :runtime | event],
      Map.put_new(measurements, :system_time, System.system_time()),
      metadata
    )
  end
end
