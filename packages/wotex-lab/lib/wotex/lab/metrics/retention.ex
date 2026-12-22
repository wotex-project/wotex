defmodule Wotex.Lab.Metrics.Retention do
  @moduledoc """
  Sets how long GreptimeDB keeps metrics.

  `plan/1` checks the name of the database and the time: from `1h` to `3650d`, default `"7d"`. `provision/2` creates or changes
  the database with your function, and then checks that the time was really set.

  Your function sends the SQL to the HTTP interface of GreptimeDB (`/v1/sql`) and returns the decoded JSON. This needs a user
  that may create databases, so use another password than for writing metrics.

  GreptimeDB 1.1.4 removes complete files. A row can therefore still be found after its time, until everything in its file is
  old. Test reports are stored elsewhere and stay.

  ## Examples

      iex> {:ok, plan} = Wotex.Lab.Metrics.Retention.plan(database: "wotex_lab")
      iex> {plan.ttl, plan.seconds}
      {"7d", 604800}
      iex> Wotex.Lab.Metrics.Retention.statements(plan)
      ["CREATE DATABASE IF NOT EXISTS wotex_lab WITH (ttl = '7d')",
       "ALTER DATABASE wotex_lab SET 'ttl' = '7d'"]
  """

  alias Wotex.Lab.{Error, Options}

  @default_ttl "7d"
  @database ~r/\A[a-z][a-z0-9_]{0,62}\z/
  @reserved ~w(public information_schema greptime_private)
  @ttl ~r/\A([1-9][0-9]{0,5})([hd])\z/
  @min_seconds 3_600
  @max_seconds 3_650 * 86_400
  @units %{
    "years" => 31_557_600,
    "year" => 31_557_600,
    "months" => 2_630_016,
    "month" => 2_630_016,
    "weeks" => 604_800,
    "week" => 604_800,
    "days" => 86_400,
    "day" => 86_400,
    "h" => 3_600,
    "m" => 60,
    "s" => 1
  }

  @enforce_keys [:database, :ttl, :seconds]
  defstruct [:database, :ttl, :seconds]

  @typedoc "The name of the database and how long it keeps data."
  @type t :: %__MODULE__{database: String.t(), ttl: String.t(), seconds: pos_integer()}

  @typedoc "Runs one generated SQL statement and returns GreptimeDB's decoded JSON body."
  @type executor :: (String.t() -> {:ok, map()} | {:error, term()})

  @doc "The default durable metric TTL."
  @spec default_ttl() :: String.t()
  def default_ttl, do: @default_ttl

  @doc "Admits `:database` and an optional `:ttl` into a retention plan."
  @spec plan(keyword()) :: {:ok, t()} | {:error, Error.t()}
  def plan(opts) do
    with :ok <- Options.validate(opts, [:database, :ttl]),
         {:ok, database} <- database(Keyword.get(opts, :database)),
         {:ok, seconds} <- ttl_seconds(Keyword.get(opts, :ttl, @default_ttl)) do
      {:ok,
       %__MODULE__{database: database, ttl: Keyword.get(opts, :ttl, @default_ttl), seconds: seconds}}
    else
      {:error, %Error{code: :invalid_options}} -> invalid("retention options are invalid")
      {:error, %Error{}} = error -> error
    end
  end

  @doc "Admits a durable metric database identifier."
  @spec database(term()) :: {:ok, String.t()} | {:error, Error.t()}
  def database(name) when is_binary(name) do
    if Regex.match?(@database, name) and name not in @reserved,
      do: {:ok, name},
      else: invalid("database must be a non-reserved lowercase identifier")
  end

  def database(_), do: invalid("database must be a non-reserved lowercase identifier")

  @doc "The fixed DDL statements that create the database and apply its TTL."
  @spec statements(t()) :: [String.t()]
  def statements(%__MODULE__{database: database, ttl: ttl}) do
    [
      "CREATE DATABASE IF NOT EXISTS #{database} WITH (ttl = '#{ttl}')",
      "ALTER DATABASE #{database} SET 'ttl' = '#{ttl}'"
    ]
  end

  @doc "The fixed read that returns the database options."
  @spec verification(t()) :: String.t()
  def verification(%__MODULE__{database: database}),
    do: "SELECT options FROM information_schema.schemata WHERE schema_name = '#{database}'"

  @doc "Parses a GreptimeDB humantime TTL, such as `7days` or `2h 30m`, into seconds."
  @spec seconds(term()) :: {:ok, pos_integer()} | {:error, Error.t()}
  def seconds(text) when is_binary(text) and byte_size(text) in 1..128 do
    parsed =
      text
      |> String.split(" ", trim: true)
      |> Enum.reduce_while({:ok, 0}, fn part, {:ok, total} ->
        with [_, count, unit] <- Regex.run(~r/\A([0-9]{1,6})([a-z]+)\z/, part),
             {:ok, factor} <- Map.fetch(@units, unit) do
          {:cont, {:ok, total + String.to_integer(count) * factor}}
        else
          _ -> {:halt, unverified()}
        end
      end)

    case parsed do
      {:ok, total} when total > 0 -> {:ok, total}
      _ -> unverified()
    end
  end

  def seconds(_), do: unverified()

  @doc """
  Runs the statements and verification through `executor` and checks the TTL.

  Returns the database, TTL text and effective seconds. A refused statement is
  `retention_refused`, an executor failure `retention_unavailable`, a missing or
  unparseable option `retention_unverified` and a different effective TTL
  `retention_not_applied`.
  """
  @spec provision(t(), executor()) :: {:ok, map()} | {:error, Error.t()}
  def provision(%__MODULE__{} = plan, executor) when is_function(executor, 1) do
    with :ok <- run_statements(plan, executor),
         {:ok, body} <- execute(executor, verification(plan), 3),
         {:ok, effective} <- effective(body) do
      if effective == plan.seconds do
        {:ok, %{database: plan.database, ttl: plan.ttl, seconds: effective}}
      else
        {:error,
         Error.new(:retention_not_applied, :retention, "effective TTL differs from the plan",
           details: %{expected_seconds: plan.seconds, effective_seconds: effective}
         )}
      end
    end
  end

  defp run_statements(plan, executor) do
    plan
    |> statements()
    |> Enum.with_index(1)
    |> Enum.reduce_while(:ok, fn {statement, step}, :ok ->
      case execute(executor, statement, step) do
        {:ok, %{"output" => [%{"affectedrows" => rows}]}} when is_integer(rows) -> {:cont, :ok}
        {:ok, _} -> {:halt, refused(step)}
        {:error, _} = error -> {:halt, error}
      end
    end)
  end

  defp execute(executor, statement, step) do
    case executor.(statement) do
      {:ok, %{"code" => code}} when is_integer(code) ->
        refused(step, code)

      {:ok, body} when is_map(body) ->
        {:ok, body}

      _ ->
        {:error,
         Error.new(:retention_unavailable, :retention, "the database did not answer",
           details: %{step: step},
           class: :unavailable
         )}
    end
  end

  defp effective(%{"output" => [%{"records" => %{"rows" => [[options]]}}]})
       when is_binary(options) do
    case Regex.run(~r/'ttl'='([^']{1,128})'/, options) do
      [_, ttl] -> seconds(ttl)
      nil -> unverified()
    end
  end

  defp effective(_), do: unverified()

  defp ttl_seconds(ttl) when is_binary(ttl) do
    with [_, count, unit] <- Regex.run(@ttl, ttl),
         seconds = String.to_integer(count) * if(unit == "h", do: 3_600, else: 86_400),
         true <- seconds >= @min_seconds and seconds <= @max_seconds do
      {:ok, seconds}
    else
      _ -> invalid("ttl must be whole hours or days from 1h to 3650d")
    end
  end

  defp ttl_seconds(_), do: invalid("ttl must be whole hours or days from 1h to 3650d")

  defp refused(step, code \\ nil) do
    {:error,
     Error.new(:retention_refused, :retention, "the database refused a retention statement",
       details: %{step: step, code: code}
     )}
  end

  defp unverified,
    do:
      {:error,
       Error.new(:retention_unverified, :retention, "the effective TTL could not be verified")}

  defp invalid(message), do: {:error, Error.new(:invalid_retention, :construction, message)}
end
