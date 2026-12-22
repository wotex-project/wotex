defmodule WotexContinuum.Delivery do
  @moduledoc """
  Says how far a message is on its way.

  It has the message, sender, receiver, attempt, status and times. A confirmed delivery needs the time
  of the confirmation, which cannot be before the time of sending. A failed one needs a
  `WotexContinuum.Failure`.

  The status is `:pending`, `:in_flight`, `:delivered`, `:acknowledged`, `:failed` or `:unknown`. Make a
  new value for each change. Sending, trying again and storing are up to you. Delivered does
  not mean that the receiver did something with it.
  """

  @behaviour WotexContinuum.Value

  alias WotexContinuum.{Contract, Error, Failure, Validation}

  @kind "delivery"
  @statuses [:pending, :in_flight, :delivered, :acknowledged, :failed, :unknown]

  @enforce_keys [
    :delivery_id,
    :item_kind,
    :item_id,
    :source,
    :destination,
    :status,
    :attempt,
    :emitted_at
  ]
  defstruct [
    :delivery_id,
    :item_kind,
    :item_id,
    :source,
    :destination,
    :status,
    :attempt,
    :sequence,
    :emitted_at,
    :acknowledged_at,
    :error,
    extensions: %{}
  ]

  @type status :: :pending | :in_flight | :delivered | :acknowledged | :failed | :unknown
  @type t :: %__MODULE__{
          delivery_id: String.t(),
          item_kind: String.t(),
          item_id: String.t(),
          source: String.t(),
          destination: String.t(),
          status: status(),
          attempt: pos_integer(),
          sequence: non_neg_integer() | nil,
          emitted_at: String.t(),
          acknowledged_at: String.t() | nil,
          error: Failure.t() | nil,
          extensions: map()
        }

  @doc "Returns the `kind` discriminator that identifies a delivery snapshot on the wire."
  @spec kind() :: String.t()
  @impl WotexContinuum.Value
  def kind, do: @kind

  @doc """
  Validates untrusted map input, or revalidates an already accepted struct,
  into a delivery snapshot. See `c:WotexContinuum.Value.from_map/1`.
  """
  @spec from_map(map() | t()) :: {:ok, t()} | {:error, Error.t()}
  @impl WotexContinuum.Value
  def from_map(%__MODULE__{} = value),
    do: from_map(Validation.struct_input(value, [:sequence, :acknowledged_at, :error]))

  def from_map(data) do
    fields = [
      :delivery_id,
      :item_kind,
      :item_id,
      :source,
      :destination,
      :status,
      :attempt,
      :sequence,
      :emitted_at,
      :acknowledged_at,
      :error,
      :extensions
    ]

    with {:ok, data} <- Contract.normalize(Contract.envelope(data, @kind), fields, @kind),
         {:ok, delivery_id} <- Validation.required(data, :delivery_id),
         {:ok, delivery_id} <- Validation.string(delivery_id, "/delivery_id"),
         {:ok, item_kind} <- Validation.required(data, :item_kind),
         {:ok, item_kind} <- Validation.string(item_kind, "/item_kind", max: 128),
         :ok <- validate_item_kind(item_kind),
         {:ok, item_id} <- Validation.required(data, :item_id),
         {:ok, item_id} <- Validation.string(item_id, "/item_id"),
         {:ok, source} <- Validation.required(data, :source),
         {:ok, source} <- Validation.string(source, "/source"),
         {:ok, destination} <- Validation.required(data, :destination),
         {:ok, destination} <- Validation.string(destination, "/destination"),
         {:ok, status} <- Validation.required(data, :status),
         {:ok, status} <- Validation.enum(status, "/status", @statuses),
         {:ok, attempt} <- Validation.required(data, :attempt),
         {:ok, attempt} <- Validation.positive_integer(attempt, "/attempt"),
         {:ok, sequence} <- optional_sequence(data),
         {:ok, emitted_at} <- Validation.required(data, :emitted_at),
         {:ok, emitted_at} <- Validation.timestamp(emitted_at, "/emitted_at"),
         {:ok, acknowledged_at} <- optional_timestamp(data, :acknowledged_at),
         {:ok, failure} <- optional_failure(data),
         :ok <- validate_status(status, acknowledged_at, failure),
         :ok <- validate_time_order(emitted_at, acknowledged_at),
         {:ok, extensions} <- Validation.extensions(Map.get(data, :extensions, %{}), "/extensions") do
      {:ok,
       %__MODULE__{
         delivery_id: delivery_id,
         item_kind: item_kind,
         item_id: item_id,
         source: source,
         destination: destination,
         status: status,
         attempt: attempt,
         sequence: sequence,
         emitted_at: emitted_at,
         acknowledged_at: acknowledged_at,
         error: failure,
         extensions: extensions
       }}
    end
  end

  @doc "The same as `from_map/1`, for code written for version 0.1."
  @spec new(map() | t()) :: {:ok, t()} | {:error, Error.t()}
  def new(data), do: from_map(data)

  @doc """
  Projects an accepted delivery snapshot onto its string-keyed wire map.
  See `c:WotexContinuum.Value.to_map/1`.
  """
  @spec to_map(t()) :: map()
  @impl WotexContinuum.Value
  def to_map(%__MODULE__{} = value) do
    Contract.base(@kind)
    |> Map.put("delivery_id", value.delivery_id)
    |> Map.put("item_kind", value.item_kind)
    |> Map.put("item_id", value.item_id)
    |> Map.put("source", value.source)
    |> Map.put("destination", value.destination)
    |> Map.put("status", Atom.to_string(value.status))
    |> Map.put("attempt", value.attempt)
    |> maybe_put("sequence", value.sequence)
    |> Map.put("emitted_at", value.emitted_at)
    |> maybe_put("acknowledged_at", value.acknowledged_at)
    |> maybe_put("error", value.error && Failure.to_map(value.error))
    |> Map.put("extensions", value.extensions)
  end

  defp optional_sequence(data) do
    case Map.fetch(data, :sequence) do
      :error -> {:ok, nil}
      {:ok, value} -> Validation.non_negative_integer(value, "/sequence")
    end
  end

  defp optional_timestamp(data, key) do
    case Map.fetch(data, key) do
      :error -> {:ok, nil}
      {:ok, value} -> Validation.timestamp(value, Error.child("/", Atom.to_string(key)))
    end
  end

  defp optional_failure(data) do
    case Map.fetch(data, :error) do
      :error -> {:ok, nil}
      {:ok, value} -> Validation.nested(value, "/error", Failure)
    end
  end

  defp validate_status(:acknowledged, acknowledged_at, nil) when is_binary(acknowledged_at), do: :ok
  defp validate_status(:failed, nil, %Failure{}), do: :ok

  defp validate_status(status, nil, nil)
       when status in [:pending, :in_flight, :delivered, :unknown],
       do: :ok

  defp validate_status(status, _, _) do
    Error.error(
      :invalid_delivery_state,
      :validation,
      "/status",
      "delivery fields do not match the status",
      %{
        status: status
      }
    )
  end

  defp validate_time_order(_, nil), do: :ok

  defp validate_time_order(emitted_at, acknowledged_at) do
    if Validation.compare_timestamps(emitted_at, acknowledged_at) in [:lt, :eq],
      do: :ok,
      else:
        Error.error(
          :invalid_time_order,
          :validation,
          "/acknowledged_at",
          "acknowledgement precedes emission"
        )
  end

  defp invalid_item_kind do
    Error.error(:unknown_kind, :validation, "/item_kind", "item kind is not registered")
  end

  defp validate_item_kind(item_kind) do
    if item_kind in WotexContinuum.kinds(), do: :ok, else: invalid_item_kind()
  end

  defp maybe_put(map, _, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)
end
