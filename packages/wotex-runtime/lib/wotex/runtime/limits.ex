defmodule Wotex.Runtime.Limits do
  @moduledoc """
  The fixed limits of the Runtime.

  | Limit | Maximum |
  | --- | ---: |
  | Request ID | 256 bytes |
  | Entries in the metadata | 64 |
  | Protocols for one Thing | 32 |
  | Forms for one operation | 128 |

  `all/0` returns them and `maximum/1` returns one. The size of values, the time of your own
  functions and the memory of a protocol package are not limited here.
  """

  @limits %{
    request_id_bytes: 256,
    metadata_entries: 64,
    binding_profiles: 32,
    forms_per_interaction: 128
  }

  @type name ::
          :request_id_bytes | :metadata_entries | :binding_profiles | :forms_per_interaction

  @doc "Returns every fixed Runtime admission limit."
  @spec all() :: %{
          request_id_bytes: 256,
          metadata_entries: 64,
          binding_profiles: 32,
          forms_per_interaction: 128
        }
  def all, do: @limits

  @doc "Returns one fixed Runtime admission limit."
  @spec maximum(name()) :: pos_integer()
  def maximum(name), do: Map.fetch!(@limits, name)

  @doc false
  @spec list_admission(term(), non_neg_integer()) :: :within | :over | :invalid
  def list_admission(values, maximum) when maximum >= 0,
    do: admit_list(values, maximum)

  defp admit_list([], _), do: :within
  defp admit_list([_ | _], 0), do: :over
  defp admit_list([_ | rest], remaining), do: admit_list(rest, remaining - 1)
  defp admit_list(_, _), do: :invalid
end
