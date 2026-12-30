defmodule Wotex.Directory.Entry do
  @moduledoc """
  A Thing Description in the directory, with its registration.

  | Function | Use |
  | --- | --- |
  | `for_storage/1` | Before you save it. Removes the time of retrieval |
  | `mark_retrieved/2` | When you return it. Adds that time |
  | `enriched_thing_description/2` | Get the document that W3C Discovery describes |
  | `active?/2` | Whether it can still be found |

  `version` goes up with each change, so that two people cannot overwrite each other's change without
  noticing. `version` and `state` are not part of the W3C document.

  The ID of the entry must be the `id` of the Thing Description. The registration is stored next to the
  document, not inside it.
  """

  alias Wotex.Directory.{Error, Identifier, Registration, ThingDescriptions}

  @enforce_keys [:identifier, :thing_description, :registration, :version, :state]
  defstruct [:identifier, :thing_description, :registration, :version, :state]

  @type state :: :active | :expired
  @type t :: %__MODULE__{
          identifier: String.t(),
          thing_description: Wotex.ThingDescription.t(),
          registration: Registration.t(),
          version: pos_integer(),
          state: state()
        }

  @spec new(String.t(), Wotex.ThingDescription.t(), Registration.t(), keyword()) ::
          {:ok, t()} | {:error, Error.t()}
  @doc "Builds a validated storage-neutral directory entry."
  def new(identifier, thing_description, registration, options \\ [])

  def new(identifier, thing_description, %Registration{} = registration, options)
      when is_list(options) do
    if valid_options?(options) do
      version = Keyword.get(options, :version, 1)
      state = Keyword.get(options, :state, :active)

      if valid_fields?(identifier, thing_description, registration, version, state) do
        {:ok,
         %__MODULE__{
           identifier: identifier,
           thing_description: thing_description,
           registration: Registration.for_storage(registration),
           version: version,
           state: state
         }}
      else
        invalid(identifier)
      end
    else
      invalid(identifier)
    end
  end

  def new(identifier, _, _, _) do
    invalid(identifier)
  end

  @spec valid?(term()) :: boolean()
  @doc "Checks a stored entry, including the absence of response-only retrieval metadata."
  def valid?(
        %__MODULE__{
          identifier: id,
          thing_description: td,
          registration: %Registration{retrieved: nil} = registration,
          version: version,
          state: state
        } = entry
      )
      when map_size(entry) == 6 do
    valid_fields?(id, td, registration, version, state)
  end

  def valid?(_), do: false

  defp valid_fields?(identifier, td, registration, version, state) do
    is_integer(version) and version > 0 and state in [:active, :expired] and
      Identifier.valid?(identifier) and Registration.valid?(registration) and
      valid_thing_description?(td, identifier)
  end

  @spec active?(t(), DateTime.t()) :: boolean()
  @doc "Says whether an entry is active at this time."
  def active?(%__MODULE__{state: :expired}, %DateTime{}), do: false

  def active?(%__MODULE__{state: :active, registration: registration}, %DateTime{} = now) do
    not Registration.expired?(registration, now)
  end

  @spec mark_retrieved(t(), DateTime.t()) :: t()
  @doc "Returns an entry whose response-only retrieval time is assigned."
  def mark_retrieved(%__MODULE__{} = entry, %DateTime{} = now) do
    %{entry | registration: Registration.mark_retrieved(entry.registration, now)}
  end

  @spec for_storage(t()) :: t()
  @doc "Removes response-only retrieval information before persistence."
  def for_storage(%__MODULE__{} = entry) do
    %{entry | registration: Registration.for_storage(entry.registration)}
  end

  @spec enriched_thing_description(t(), keyword()) ::
          {:ok, Wotex.ThingDescription.t()} | {:error, Error.t()}
  @doc "Returns the Thing Description enriched with Discovery registration information."
  def enriched_thing_description(%__MODULE__{} = entry, options \\ []) do
    ThingDescriptions.enriched(
      entry.thing_description,
      entry.registration,
      options,
      :get
    )
  end

  defp safe_identifier(identifier) when is_binary(identifier), do: identifier
  defp safe_identifier(_), do: nil

  defp invalid(identifier) do
    {:error,
     Error.new(:invalid_request, :validation, :service, identifier: safe_identifier(identifier))}
  end

  defp valid_options?(options) do
    Keyword.keyword?(options) and Enum.all?(Keyword.keys(options), &(&1 in [:version, :state]))
  end

  defp valid_thing_description?(
         %Wotex.ThingDescription{document: document, source: source, changed?: changed} =
           thing_description,
         identifier
       )
       when is_map(document) and (is_nil(source) or is_binary(source)) and is_boolean(changed) do
    case Wotex.ThingDescription.validate(thing_description) do
      {:ok, _} ->
        ThingDescriptions.id(thing_description) == identifier and
          not Map.has_key?(Wotex.ThingDescription.to_map(thing_description), "registration")

      {:error, _} ->
        false
    end
  end

  defp valid_thing_description?(_, _), do: false
end
