defmodule WotexLabWorkbench.QueryStatusTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias WotexLabWorkbench.Observability.QueryStatus

  doctest QueryStatus

  test "a wrong request is never reported as a problem of the server" do
    for code <- ~w(request query filter aggregation range step quantile prompt context) do
      assert QueryStatus.for_code(String.to_existing_atom("invalid_" <> code)) == 400
    end
  end

  test "every limit asks the client to wait" do
    for code <- ~w(tenant_concurrency tenant_rate_limited hosted_capacity too_many_queries
                   hosted_investigation_capacity inspection_active inspection_capacity)a do
      assert QueryStatus.for_code(code) == 429
    end
  end
end
