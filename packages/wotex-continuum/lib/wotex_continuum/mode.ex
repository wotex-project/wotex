defmodule WotexContinuum.Mode do
  @moduledoc """
  Says where something runs and whether it has a connection.

  These are separate, because a system in your own building can lose its connection for a while.
  `deployments/0` and `connectivity_states/0` list the choices. An `:air_gapped` system must be
  `:disconnected`.

  You report the connection; the package does not test it.
  """

  @behaviour WotexContinuum.Value

  alias WotexContinuum.{Contract, Error, Validation}

  @deployments [:saas, :hybrid, :connected_onprem, :air_gapped]
  @connectivity_states [:connected, :intermittent, :disconnected]
  @kind "mode"

  @enforce_keys [:deployment, :connectivity]
  defstruct [:deployment, :connectivity, extensions: %{}]

  @type deployment :: :saas | :hybrid | :connected_onprem | :air_gapped
  @type connectivity :: :connected | :intermittent | :disconnected
  @type t :: %__MODULE__{deployment: deployment(), connectivity: connectivity(), extensions: map()}

  @doc "Returns the `kind` discriminator that identifies a mode on the wire."
  @spec kind() :: String.t()
  @impl WotexContinuum.Value
  def kind, do: @kind

  @doc "Returns the supported deployment values."
  @spec deployments() :: nonempty_list(deployment())
  def deployments, do: @deployments

  @doc "Returns the supported connectivity values."
  @spec connectivity_states() :: nonempty_list(connectivity())
  def connectivity_states, do: @connectivity_states

  @doc """
  Validates untrusted map input, or revalidates an already accepted struct,
  into a mode. See `c:WotexContinuum.Value.from_map/1`.
  """
  @spec from_map(map() | t()) :: {:ok, t()} | {:error, Error.t()}
  @impl WotexContinuum.Value
  def from_map(%__MODULE__{} = value), do: from_map(Map.from_struct(value))

  def from_map(data) do
    fields = [:deployment, :connectivity, :extensions]

    with {:ok, data} <- Contract.normalize(Contract.envelope(data, @kind), fields, @kind),
         {:ok, deployment} <- Validation.required(data, :deployment),
         {:ok, deployment} <- Validation.enum(deployment, "/deployment", @deployments),
         {:ok, connectivity} <- Validation.required(data, :connectivity),
         {:ok, connectivity} <-
           Validation.enum(connectivity, "/connectivity", @connectivity_states),
         :ok <- validate_air_gap(deployment, connectivity),
         {:ok, extensions} <- Validation.extensions(Map.get(data, :extensions, %{}), "/extensions") do
      {:ok, %__MODULE__{deployment: deployment, connectivity: connectivity, extensions: extensions}}
    end
  end

  @doc "The same as `from_map/1`, for code written for version 0.1."
  @spec new(map() | t()) :: {:ok, t()} | {:error, Error.t()}
  def new(data), do: from_map(data)

  @doc """
  Projects an accepted mode onto its string-keyed wire map.
  See `c:WotexContinuum.Value.to_map/1`.
  """
  @spec to_map(t()) :: map()
  @impl WotexContinuum.Value
  def to_map(%__MODULE__{} = value) do
    Contract.base(@kind)
    |> Map.put("deployment", Atom.to_string(value.deployment))
    |> Map.put("connectivity", Atom.to_string(value.connectivity))
    |> Map.put("extensions", value.extensions)
  end

  defp validate_air_gap(:air_gapped, connectivity) when connectivity != :disconnected do
    Error.error(
      :invalid_mode,
      :validation,
      "/connectivity",
      "air-gapped deployment requires disconnected upstream connectivity"
    )
  end

  defp validate_air_gap(_, _), do: :ok
end
