defmodule WotexContinuum.ObservationProposal do
  @moduledoc """
  A value of a Property or Event, sent for you to accept or refuse.

  It has the Thing and name, the value, the time, the place where it was measured, and optionally a
  sequence number, quality and evidence. A system that was offline can send these later.

  It is a proposal because an old value can arrive after a new one, or from someone who may not send
  it. Check that before you store it as the current value.
  """

  @behaviour WotexContinuum.Value

  alias WotexContinuum.{Contract, Error, EvidenceReference, ExecutionScope, Validation}

  @kind "observation_proposal"
  @affordance_types [:property, :event]

  @enforce_keys [
    :proposal_id,
    :thing_id,
    :affordance_type,
    :affordance_name,
    :value,
    :observed_at,
    :context
  ]
  defstruct [
    :proposal_id,
    :thing_id,
    :affordance_type,
    :affordance_name,
    :value,
    :observed_at,
    :sequence,
    :context,
    quality: %{},
    evidence: [],
    extensions: %{}
  ]

  @type affordance_type :: :property | :event
  @type t :: %__MODULE__{
          proposal_id: String.t(),
          thing_id: String.t(),
          affordance_type: affordance_type(),
          affordance_name: String.t(),
          value: term(),
          observed_at: String.t(),
          sequence: non_neg_integer() | nil,
          quality: map(),
          evidence: [EvidenceReference.t()],
          context: ExecutionScope.t(),
          extensions: map()
        }

  @doc "Returns the `kind` discriminator that identifies an observation proposal on the wire."
  @spec kind() :: String.t()
  @impl WotexContinuum.Value
  def kind, do: @kind

  @doc """
  Validates untrusted map input, or revalidates an already accepted struct,
  into an observation proposal. See `c:WotexContinuum.Value.from_map/1`.
  """
  @spec from_map(map() | t()) :: {:ok, t()} | {:error, Error.t()}
  @impl WotexContinuum.Value
  def from_map(%__MODULE__{} = value), do: from_map(Validation.struct_input(value, [:sequence]))

  def from_map(data) do
    fields = [
      :proposal_id,
      :thing_id,
      :affordance_type,
      :affordance_name,
      :value,
      :observed_at,
      :sequence,
      :quality,
      :evidence,
      :context,
      :extensions
    ]

    with {:ok, data} <- Contract.normalize(Contract.envelope(data, @kind), fields, @kind),
         {:ok, proposal_id} <- Validation.required(data, :proposal_id),
         {:ok, proposal_id} <- Validation.string(proposal_id, "/proposal_id"),
         {:ok, thing_id} <- Validation.required(data, :thing_id),
         {:ok, thing_id} <- Validation.iri(thing_id, "/thing_id"),
         {:ok, affordance_type} <- Validation.required(data, :affordance_type),
         {:ok, affordance_type} <-
           Validation.enum(affordance_type, "/affordance_type", @affordance_types),
         {:ok, affordance_name} <- Validation.required(data, :affordance_name),
         {:ok, affordance_name} <- Validation.string(affordance_name, "/affordance_name"),
         {:ok, value} <- Validation.required(data, :value),
         {:ok, value} <- Validation.json_value(value, "/value"),
         {:ok, observed_at} <- Validation.required(data, :observed_at),
         {:ok, observed_at} <- Validation.timestamp(observed_at, "/observed_at"),
         {:ok, sequence} <- optional_sequence(data),
         {:ok, quality} <- Validation.json_value(Map.get(data, :quality, %{}), "/quality"),
         :ok <- quality_object(quality),
         {:ok, evidence} <-
           Validation.structs(Map.get(data, :evidence, []), "/evidence", EvidenceReference),
         {:ok, context} <- Validation.required(data, :context),
         {:ok, context} <- Validation.nested(context, "/context", ExecutionScope),
         {:ok, extensions} <- Validation.extensions(Map.get(data, :extensions, %{}), "/extensions") do
      {:ok,
       %__MODULE__{
         proposal_id: proposal_id,
         thing_id: thing_id,
         affordance_type: affordance_type,
         affordance_name: affordance_name,
         value: value,
         observed_at: observed_at,
         sequence: sequence,
         quality: quality,
         evidence: evidence,
         context: context,
         extensions: extensions
       }}
    end
  end

  @doc "The same as `from_map/1`, for code written for version 0.1."
  @spec new(map() | t()) :: {:ok, t()} | {:error, Error.t()}
  def new(data), do: from_map(data)

  @doc """
  Projects an accepted observation proposal onto its string-keyed wire map.
  See `c:WotexContinuum.Value.to_map/1`.
  """
  @spec to_map(t()) :: map()
  @impl WotexContinuum.Value
  def to_map(%__MODULE__{} = value) do
    Contract.base(@kind)
    |> Map.put("proposal_id", value.proposal_id)
    |> Map.put("thing_id", value.thing_id)
    |> Map.put("affordance_type", Atom.to_string(value.affordance_type))
    |> Map.put("affordance_name", value.affordance_name)
    |> Map.put("value", value.value)
    |> Map.put("observed_at", value.observed_at)
    |> maybe_put("sequence", value.sequence)
    |> Map.put("quality", value.quality)
    |> Map.put("evidence", Enum.map(value.evidence, &EvidenceReference.to_map/1))
    |> Map.put("context", ExecutionScope.to_map(value.context))
    |> Map.put("extensions", value.extensions)
  end

  defp optional_sequence(data) do
    case Map.fetch(data, :sequence) do
      :error -> {:ok, nil}
      {:ok, value} -> Validation.non_negative_integer(value, "/sequence")
    end
  end

  defp quality_object(value) when is_map(value), do: :ok

  defp quality_object(_),
    do: Error.error(:invalid_type, :validation, "/quality", "expected an object")

  defp maybe_put(map, _, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)
end
