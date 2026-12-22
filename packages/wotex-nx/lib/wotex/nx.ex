defmodule Wotex.Nx do
  @moduledoc """
  Turns readings from Things into Nx tensors, and model output back into values.

  | Step | Module |
  | --- | --- |
  | Describe the model's input | `Wotex.Nx.Feature`, `Wotex.Nx.Schema` |
  | Hold one reading | `Wotex.Nx.Observation` |
  | Choose the reading for each point in time | `Wotex.Nx.Window` |
  | Build the batch | `Wotex.Nx.Encoder`, `Wotex.Nx.Encoded` |
  | Describe the model's output | `Wotex.Nx.OutputSchema` |
  | Read the output | `Wotex.Nx.Decoder` |

  The same input always gives the same result. The package reads no clock, runs no model
  and starts no process. A `Wotex.Nx.ActionProposal` is a suggestion; invoking the Action
  is up to your application.
  """

  @quality_codes %{good: 0, uncertain: 1, bad: 2, missing: 3}

  @doc """
  Returns the stable quality-code mapping used in encoded batch vectors.

  The mapping is public because model contracts and explanation tooling must
  bind each numeric code to the same quality meaning as the encoder.
  """
  @spec quality_codes() :: %{good: 0, uncertain: 1, bad: 2, missing: 3}
  def quality_codes, do: @quality_codes
end
