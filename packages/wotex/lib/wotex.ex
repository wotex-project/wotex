defmodule Wotex do
  @moduledoc """
  Reads, checks and writes W3C Thing Descriptions and Thing Models.

  | To work with | Use |
  | --- | --- |
  | The description of a device | `Wotex.ThingDescription` |
  | A template for many devices | `Wotex.ThingModel` |
  | One Property, Action or Event | `Wotex.PropertyAffordance`, `Wotex.ActionAffordance`, `Wotex.EventAffordance` |
  | The way to reach one of them | `Wotex.Form` |
  | The type of a value | `Wotex.DataSchema` |
  | What went wrong | `Wotex.Error` |

  This module has the W3C addresses and media types that these documents use. The package
  follows Thing Description 1.1 of 5 December 2023.

  ## Examples

      iex> json = ~S({
      ...>   "@context":"https://www.w3.org/2022/wot/td/v1.1",
      ...>   "title":"Lamp",
      ...>   "security":["nosec_sc"],
      ...>   "securityDefinitions":{"nosec_sc":{"scheme":"nosec"}}
      ...> })
      iex> {:ok, td} = Wotex.ThingDescription.parse(json)
      iex> Wotex.ThingDescription.to_map(td)["title"]
      "Lamp"

  The package does not talk to devices or store anything. Loading it starts no process and
  reads no files.
  """

  @td_context_1_1 "https://www.w3.org/2022/wot/td/v1.1"
  @td_media_type "application/td+json"
  @tm_media_type "application/tm+json"

  @doc """
  Returns the exact TD 1.1 context URI supported as the production baseline.

      iex> Wotex.td_context_1_1()
      "https://www.w3.org/2022/wot/td/v1.1"
  """
  @spec td_context_1_1() :: String.t()
  def td_context_1_1, do: @td_context_1_1

  @doc """
  Returns the registered media type for a JSON Thing Description.

      iex> Wotex.td_media_type()
      "application/td+json"
  """
  @spec td_media_type() :: String.t()
  def td_media_type, do: @td_media_type

  @doc """
  Returns the registered media type for a JSON Thing Model.

      iex> Wotex.tm_media_type()
      "application/tm+json"
  """
  @spec tm_media_type() :: String.t()
  def tm_media_type, do: @tm_media_type
end
