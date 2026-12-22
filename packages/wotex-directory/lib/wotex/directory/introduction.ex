defmodule Wotex.Directory.Introduction do
  @moduledoc """
  Lets clients find the directory itself.

  Clients look at `/.well-known/wot`. Give the Thing Description of your directory to `new/1`, and let your
  web server return it at `path` with the media type `application/td+json`.

  This is not the list of Things. For that, clients use the operations that are in that Thing Description.
  """

  alias Wotex.Directory.Error

  @path "/.well-known/wot"
  @media_type "application/td+json"

  @enforce_keys [:path, :media_type, :thing_description]
  defstruct [:path, :media_type, :thing_description]

  @type t :: %__MODULE__{
          path: String.t(),
          media_type: String.t(),
          thing_description: Wotex.ThingDescription.t()
        }

  @spec new(term()) :: {:ok, t()} | {:error, Error.t()}
  @doc "Builds the well-known Introduction value from the directory Thing Description."
  def new(%Wotex.ThingDescription{} = thing_description) do
    case Wotex.ThingDescription.validate(thing_description) do
      {:ok, validated} ->
        {:ok,
         %__MODULE__{
           path: @path,
           media_type: @media_type,
           thing_description: validated
         }}

      {:error, _} ->
        invalid()
    end
  end

  def new(_), do: invalid()

  defp invalid, do: {:error, Error.new(:invalid_service, :configuration, :introduction)}
end
