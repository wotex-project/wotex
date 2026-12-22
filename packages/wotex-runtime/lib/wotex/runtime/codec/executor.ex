defmodule Wotex.Runtime.Codec.Executor do
  @moduledoc """
  Runs a decoder, for example in a separate program.

  `Wotex.Runtime.Codec.Beam` does this for trusted Elixir code. Write your own if the decoder
  must be isolated.

  In `c:decode/4` you must check that the decoder is still permitted, watch the deadline, check
  the output and stop the decoder when it takes too long. Return a
  `Wotex.Runtime.Codec.Result` that belongs to the call. You also start and supervise what you
  need; the Runtime does not.
  """
  alias Wotex.Runtime.Codec.{Call, Result}
  alias Wotex.Runtime.Implementation.Error
  @doc "Executes one admitted decode under the original deadline and generation."
  @callback decode(binary(), map(), Call.t(), term()) :: {:ok, Result.t()} | {:error, Error.t()}
end
