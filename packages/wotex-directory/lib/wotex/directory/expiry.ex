defmodule Wotex.Directory.Expiry do
  @moduledoc """
  The result of removing expired entries.

  It has the time that was used and the entries.

  | Strategy | What happened |
  | --- | --- |
  | `:purge` | They were deleted |
  | `:retain` | They were marked as `:expired` and cannot be found any more |

  Nothing happens by itself. Call `Wotex.Directory.expire/3` regularly, for example with a timer. Each call
  handles a limited number of entries.
  """

  alias Wotex.Directory.Entry

  @enforce_keys [:strategy, :cutoff, :entries]
  defstruct [:strategy, :cutoff, :entries]

  @type t :: %__MODULE__{
          strategy: :purge | :retain,
          cutoff: DateTime.t(),
          entries: [Entry.t()]
        }
end
