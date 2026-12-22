defmodule WotexLabWorkbench.Observability.QueryStatus do
  @moduledoc """
  The HTTP status for an error of a metrics query or a question to the AI model.

  | Status | Cause |
  | --- | --- |
  | 400 | The request is wrong. Sending it again does not help |
  | 409 | The clock was set back |
  | 422 | The query is not possible, or too large |
  | 429 | Too many at once. Try again later |
  | 502 | GreptimeDB refused the query or gave an unexpected answer |
  | 503 | Not available now. This is also the status of an unknown error |
  | 504 | Too slow |
  """

  @statuses %{
    invalid_request: 400,
    invalid_query: 400,
    invalid_filter: 400,
    invalid_aggregation: 400,
    invalid_range: 400,
    invalid_step: 400,
    invalid_quantile: 400,
    invalid_prompt: 400,
    invalid_context: 400,
    clock_rollback: 409,
    unsupported_query: 422,
    query_too_large: 422,
    output_too_large: 422,
    too_many_queries: 429,
    inspection_active: 429,
    inspection_capacity: 429,
    tenant_concurrency: 429,
    tenant_rate_limited: 429,
    hosted_capacity: 429,
    hosted_investigation_capacity: 429,
    durable_refused: 502,
    durable_invalid_response: 502,
    deadline_exceeded: 504
  }

  @doc """
  Returns the status for the code of an error.

      iex> WotexLabWorkbench.Observability.QueryStatus.for_code(:invalid_filter)
      400
      iex> WotexLabWorkbench.Observability.QueryStatus.for_code(:something_else)
      503
  """
  @spec for_code(atom()) :: 400..504
  def for_code(code) when is_atom(code), do: Map.get(@statuses, code, 503)
end
