defmodule Wotex.Runtime.Retry do
  @moduledoc """
  Says whether to try a failed request again, and how long to wait.

  It returns `:stop` or `{:retry, milliseconds}`. You wait and send the request yourself.

  Only errors that can pass are tried again, and only for reading a Property or querying an
  Action. Doing something twice can be dangerous, so for other operations you must say that it
  is safe with `idempotent?: true`.

  | Option | Value |
  | --- | --- |
  | `:attempt` | The attempt that failed, from 1 |
  | `:max_attempts` | The highest number of attempts |
  | `:delay` | Milliseconds to wait |
  | `:idempotent?` | Whether the operation can safely be done twice |

  A wrong or unknown option gives `:stop`, never a retry.
  """

  alias Wotex.Runtime.Error

  @retryable_classes [:timeout, :unavailable, :rate_limited]
  @safe_operations [:readproperty, :queryaction]
  @operations Wotex.Runtime.operations()
  @options [:attempt, :max_attempts, :delay, :idempotent?]

  @type decision :: :stop | {:retry, non_neg_integer()}

  @doc "Returns a retry decision using explicit attempt and delay inputs."
  @spec decision(atom(), atom() | Error.t(), keyword()) :: decision()
  def decision(operation, failure_class, opts \\ [])

  def decision(operation, %Error{} = error, opts), do: decision(operation, Error.class(error), opts)

  def decision(operation, failure_class, opts) when operation in @operations do
    case admit_options(opts, %{}) do
      {:ok, options} ->
        attempt = Map.get(options, :attempt, 1)
        max_attempts = Map.get(options, :max_attempts, 1)
        delay = Map.get(options, :delay, 0)
        idempotent? = Map.get(options, :idempotent?, operation in @safe_operations)

        if retry?(failure_class, idempotent?, attempt, max_attempts, delay) do
          {:retry, delay}
        else
          :stop
        end

      :error ->
        :stop
    end
  end

  def decision(_, _, _), do: :stop

  # Four distinct keys mean admission visits at most five list cells, including
  # the rejecting cell. Malformed and improper lists use the same stop path.
  defp admit_options([], options), do: {:ok, options}

  defp admit_options([{key, value} | rest], options)
       when key in @options and not is_map_key(options, key),
       do: admit_options(rest, Map.put(options, key, value))

  defp admit_options(_, _), do: :error

  defp retry?(failure_class, true, attempt, max_attempts, delay)
       when failure_class in @retryable_classes and is_integer(attempt) and attempt > 0 and
              is_integer(max_attempts) and attempt < max_attempts and is_integer(delay) and
              delay >= 0,
       do: true

  defp retry?(_, _, _, _, _), do: false
end
