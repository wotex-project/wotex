defmodule Wotex.Streams.LiveCamera.Profile do
  @moduledoc false

  alias Wotex.Streams.{Descriptor, Schema}

  @contracts ~w(parameter_schema security_contract timing_contract resource_contract lifecycle_contract)

  @doc "Builds the registration and its single-track requirements from the same pinned bytes."
  @spec build(binary(), binary(), iodata()) :: map()
  def build(schema, vector, implementation) do
    rules = JSON.decode!(schema)
    base = %{"id" => rules["id"], "version" => rules["version"], "sha256" => digest(schema)}
    roles = rules["roles"]
    format = named(base, "h264")

    registration =
      rules
      |> Map.take(~w(directions operations roles))
      |> Map.merge(Map.new(@contracts, &{&1, named(base, &1)}))
      |> Map.merge(%{
        "profile" => base,
        "implementation_ref" => named(base, "implementation", implementation),
        "vector_ref" => named(base, "vectors", vector),
        "format_contracts" => [format]
      })

    %{
      registration: registration,
      role: hd(roles),
      format: format,
      rate: rules["timing_contract"]["rate"],
      maximum: rules["resource_contract"]["max_payload_bytes"]
    }
  end

  defp digest(bytes), do: Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
  defp named(base, name), do: %{base | "id" => base["id"] <> ":" <> name}
  defp named(base, name, bytes), do: named(%{base | "sha256" => digest(bytes)}, name)

  @doc "Checks both the caller's pin and the descriptor's own profile reference."
  @spec admit(
          %{required(:registration) => map(), optional(atom()) => term()},
          term(),
          term(),
          term()
        ) ::
          {:ok, %{descriptor: map(), flags: [String.t(), ...], operations: [String.t()]}}
          | {:error, map()}
  def admit(%{registration: expected} = rules, pin, descriptor, limits) do
    with :ok <- check_pin(expected, pin),
         {:ok, descriptor} <- Descriptor.new(descriptor, limits),
         true <- descriptor["profile"] === expected["profile"],
         :ok <- track(rules, descriptor) do
      {:ok,
       %{
         descriptor: descriptor,
         operations: expected["operations"] -- ["renew"],
         flags: ["discontinuity"]
       }}
    else
      false -> Schema.error("unsupported_profile")
      error -> error
    end
  end

  defp check_pin(expected, expected), do: :ok

  defp check_pin(%{"profile" => %{"id" => id}}, %{"profile" => %{"id" => id}}),
    do: Schema.error("stale_basis")

  defp check_pin(_, _), do: Schema.error("unsupported_profile")

  defp track(
         %{role: role, format: format, rate: rate, maximum: maximum},
         %{
           "direction" => "receive",
           "requires" => [],
           "tracks" => [
             %{
               "role" => role,
               "format_ref" => format,
               "maximum_frame_bytes" => maximum,
               "clock" => %{"rate_n" => rate, "rate_d" => 1}
             }
           ]
         }
       ),
       do: :ok

  defp track(_, _), do: Schema.error("unsupported_format")

  @doc "Computes the identity of the complete private input."
  @spec basis(map(), map()) :: binary()
  def basis(descriptor, route),
    do: :crypto.hash(:sha256, :erlang.term_to_binary({descriptor, route}, [:deterministic]))

  @doc "Requires an intact binding, authorization basis and separate producer at session start."
  @spec check(map(), term(), {:ok, map()} | {:error, map()}) :: :ok | {:error, map()}
  def check(o, route, {:ok, installed}) do
    if installed.profile === o.profile and installed.binding === o.binding and
         o.basis === basis(o.descriptor, route) and o.producer not in [o.owner, o.receiver],
       do: :ok,
       else: Schema.error("stale_basis")
  end

  def check(_, _, {:error, _} = error), do: error
end
