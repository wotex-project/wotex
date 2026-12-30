defmodule Wotex.Zigbee.Check.Device.Reader do
  @moduledoc false

  alias Wotex.Zigbee.Check.Device.Plan
  alias Wotex.Zigbee.Check.Qualification.Contract, as: C
  alias Wotex.Zigbee.Continuity.Profile
  alias Wotex.Zigbee.{Handle, Interview, Reporting}

  @fields ~w(duration_ms max_gap_ms minimum_reports poll_ms batch timeout_ms remote_endpoint
             profile_id cluster attribute_id type manufacturer)a

  @spec binding_digest(Profile.t(), Interview.t()) :: {:ok, binary()} | {:error, :invalid_binding}
  def binding_digest(profile, request) do
    if Profile.valid?(profile) and Interview.valid?(request) and
         profile.coordinator_ieee != request.peer_ieee do
      {:ok, C.digest(:erlang.term_to_binary({profile, request}, [:deterministic]))}
    else
      {:error, :invalid_binding}
    end
  rescue
    _ -> {:error, :invalid_binding}
  end

  # Use only an owner the consumer has already opened and pinned. A
  # preflight refusal must leave its event queue and all devices alone.
  @spec observe(
          Path.t(),
          binary(),
          :mains | :sleepy,
          Handle.t(),
          Profile.t(),
          Interview.t(),
          {pid(), reference()} | nil
        ) :: {:ok, map()} | {:error, atom()}
  def observe(path, pin, role, owner, profile, request, ready \\ nil) do
    with {:ok, sample} <- preflight(path, pin, role, profile, request),
         {:ok, counts} <- Reporting.observe(owner, profile, request, sample, ready) do
      data =
        counts
        |> Map.delete(:within_limits)
        |> Map.update!(:cohort_sha256, &Base.encode16(&1, case: :lower))
        |> Map.put(:plan_sha256, pin)
        |> Map.new(fn {key, value} -> {Atom.to_string(key), value} end)
        |> Map.put("role", Atom.to_string(role))

      if preflight(path, pin, role, profile, request) == {:ok, sample},
        do: {:ok, data},
        else: {:error, :plan_changed}
    end
  end

  defp preflight(path, pin, role, profile, request) do
    true = role in [:mains, :sleepy]
    name = Atom.to_string(role)
    %{inventory: inv} = Plan.load!(path, pin)
    true = Map.has_key?(inv["grants"], "reporting_soak")
    {:ok, digest} = binding_digest(profile, request)
    ^digest = inv["bindings"][name]
    true = Base.encode16(profile.firmware_sha256, case: :lower) == inv["cohort"]["firmware"]
    {:ok, installation} = Reporting.installation_digest()
    ^installation = inv["cohort"]["installation"]
    sample = Enum.find(inv["samples"], &(&1["role"] == name))
    fields = Map.new(@fields, &{&1, Map.fetch!(sample, Atom.to_string(&1))})
    identity = Base.decode16!(inv["inventory_sha256"], case: :lower)
    {:ok, Map.merge(fields, %{role: role, inventory_sha256: identity})}
  rescue
    _ -> {:error, :invalid_plan}
  end
end
