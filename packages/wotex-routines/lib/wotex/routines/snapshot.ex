defmodule Wotex.Routines.Snapshot do
  @moduledoc """
  Holds everything that a routine may look at when it decides.

  A snapshot is one consistent view: the active routines, the resources and the latest fact
  of every source. `new/4` checks it against the program.

  | Member | Value |
  | --- | --- |
  | `"id"` | Your name for this snapshot |
  | `"membership_generation"` | The version of the list of active routines |
  | `"active_programs"` | The `ir_digest` of each active routine |
  | `"resource_revisions"` | The current version of each Thing and resource that the program uses |
  | `"binding_bases"` | For each binding, the source that you expect |
  | `"facts"` | For each binding, a `Wotex.Routines.Fact`, or `nil` if there is none |

  Name every binding of the program and no others. For a value from a device profile, get
  the member of `"binding_bases"` from `Wotex.Routines.Input.binding_basis/3`. If it does not
  match the program, the error is `:stale_binding_basis`.

  A fact may be old or of poor quality. That is not an error here; the routine then treats
  the value as unknown.

  Collect all members at the same moment, for example in one database transaction. This
  module cannot see whether they are current.
  """

  alias Wotex.Routines.{Compiler, Error, ExternalBinding, Fact, Limits, Profile, Validation}

  @enforce_keys [:data]
  defstruct [:data]
  @type t :: %__MODULE__{data: map()}

  @fields ~w(id membership_generation active_programs resource_revisions binding_bases facts)
  @basis_fields ~w(profile_digest source_id source_epoch source_time_basis)

  @doc "Checks complete binding/resource coverage and facts against a current Program."
  @spec new(term(), term(), Profile.t(), Limits.t()) :: {:ok, t()} | {:error, Error.t()}
  def new(input, program, profile, limits) do
    with {:ok, profile} <- Profile.new(profile),
         {:ok, program} <- Compiler.to_map(program, profile, limits),
         {:ok, data} <- for_program(input, program, profile, limits) do
      {:ok, %__MODULE__{data: data}}
    end
  end

  # Call only with the immutable program regenerated for this operation.
  @doc false
  @spec for_program(term(), map(), Profile.t(), Limits.t()) :: {:ok, map()} | {:error, Error.t()}
  def for_program(input, program, profile, limits) do
    with {:ok, data, limits} <- Validation.admit(input, limits, __MODULE__),
         :ok <- Validation.fields(data, @fields),
         :ok <- Validation.text(data["id"], "/id"),
         :ok <- Validation.text(data["membership_generation"], "/membership_generation"),
         :ok <- Validation.strings(data["active_programs"], "/active_programs"),
         :ok <- active_bound(data["active_programs"], profile),
         :ok <- Validation.each(data["active_programs"], &Validation.digest(&1, "/active_programs")),
         :ok <- resources(data["resource_revisions"], program, limits),
         :ok <- binding_bases(data["binding_bases"], program, limits),
         :ok <- facts(data["facts"], Map.keys(program["context"]["bindings"]), limits) do
      {:ok, data}
    end
  end

  defp active_bound(programs, profile) do
    if length(programs) <= profile.data["active_definitions"],
      do: :ok,
      else: Error.refusal(:definition_bound, "/active_programs")
  end

  @doc "Revalidates a complete snapshot before projection."
  @spec to_map(term(), term(), Profile.t(), Limits.t()) :: {:ok, map()} | {:error, Error.t()}
  def to_map(snapshot, program, profile, limits) do
    with {:ok, snapshot} <- new(snapshot, program, profile, limits), do: {:ok, snapshot.data}
  end

  defp resources(data, program, limits) do
    names =
      program["context"]["bindings"]
      |> Map.values()
      |> Enum.flat_map(&[&1["thing_id"] | Map.values(&1["resource_roles"])])
      |> Enum.uniq()

    with :ok <- Validation.fields(data, names) do
      Validation.each(Map.values(data), &Validation.integer(&1, limits, "/resource_revisions", 0))
    end
  end

  defp binding_bases(data, program, limits) do
    with :ok <- Validation.fields(data, Map.keys(program["context"]["bindings"])) do
      Validation.each(Map.to_list(data), &binding_basis(&1, program, limits))
    end
  end

  defp binding_basis(
         {name, %{"format" => "wotex.routines.external-binding@1"} = basis},
         program,
         limits
       ),
       do: ExternalBinding.validate(basis, name, program, limits, :stale_binding_basis)

  defp binding_basis({name, basis}, program, _) do
    with :ok <- Validation.fields(basis, @basis_fields),
         :ok <- Validation.digest(basis["profile_digest"], "/binding_bases"),
         :ok <- Validation.text(basis["source_id"], "/binding_bases"),
         :ok <- Validation.text(basis["source_epoch"], "/binding_bases"),
         :ok <- optional_clock_basis(basis["source_time_basis"]) do
      expected = program["context"]["bindings"][name]["basis"]["semantic_digest"]
      if basis["profile_digest"] == expected, do: :ok, else: Error.refusal(:stale_binding_basis)
    end
  end

  defp optional_clock_basis(nil), do: :ok

  defp optional_clock_basis(digest),
    do: Validation.digest(digest, "/binding_bases/source_time_basis")

  defp facts(data, names, limits) do
    with :ok <- Validation.fields(data, names) do
      Validation.each(Map.values(data), fn
        nil ->
          :ok

        value ->
          case Fact.new(value, limits) do
            {:ok, _} -> :ok
            error -> error
          end
      end)
    end
  end
end
