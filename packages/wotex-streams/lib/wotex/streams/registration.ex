defmodule Wotex.Streams.Registration do
  @moduledoc """
  Checks an explicit installed stream profile against a consumer pin.

  Both inputs are inert maps. Supply the pin from independent consumer
  storage. No operation discovers a module, resolves private parameters,
  opens a connection or grants authority.
  """

  alias Wotex.Streams.{Descriptor, Schema}

  @contracts ~w(implementation_ref parameter_schema security_contract timing_contract resource_contract lifecycle_contract vector_ref)

  @doc """
  Validates one closed registration with the supplied metadata limits.

  Use nonempty sorted sets for roles, directions, operations and format
  contracts. Sort exact references by id, version and digest.
  """
  @spec new(term(), term()) :: {:ok, map()} | {:error, Wotex.Streams.error()}
  def new(value, limits), do: Schema.validate("registration", value, limits)

  @doc """
  Checks identity, direction, required references, every track and one operation.

  An exact match returns `:ok`. The chosen binding must still check supported
  combinations of tracks, clocks, parameters and security policy before use.
  """
  @spec check(term(), term(), term(), term(), term()) :: :ok | {:error, Wotex.Streams.error()}
  def check(pin, installed, descriptor, operation, limits) do
    with true <- Schema.valid_limits?(limits),
         :ok <- identity(pin, installed),
         {:ok, _} <- new(pin, limits),
         :ok <- exact(pin, installed),
         {:ok, d} <- Descriptor.new(descriptor, limits),
         :ok <- identity(pin, d),
         :ok <- exact(pin["profile"], d["profile"]) do
      supported(pin, d, operation)
    else
      false -> Schema.error("invalid_input")
      error -> error
    end
  end

  defp identity(%{"profile" => %{"id" => id}}, %{"profile" => %{"id" => other}})
       when is_binary(id) and byte_size(id) <= 256 and id === other, do: :ok

  defp identity(_, _), do: Schema.error("unsupported_profile")

  defp exact(left, right) when left === right, do: :ok
  defp exact(_, _), do: Schema.error("stale_basis")

  defp supported(pin, d, operation) do
    formats = MapSet.new(pin["format_contracts"])
    roles = MapSet.new(pin["roles"])
    references = Enum.reduce(@contracts, formats, &MapSet.put(&2, pin[&1]))

    cond do
      d["direction"] not in pin["directions"] ->
        Schema.error("unsupported_profile")

      not Enum.all?(d["requires"], &MapSet.member?(references, &1)) ->
        Schema.error("unsupported_profile")

      not Enum.all?(d["tracks"], &track?(&1, roles, formats)) ->
        Schema.error("unsupported_format")

      operation not in pin["operations"] ->
        Schema.error("unsupported_operation")

      true ->
        :ok
    end
  end

  defp track?(track, roles, formats) do
    MapSet.member?(roles, track["role"]) and MapSet.member?(formats, track["format_ref"])
  end
end
