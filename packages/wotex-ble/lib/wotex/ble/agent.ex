defmodule Wotex.BLE.Agent do
  @moduledoc """
  Answers questions while pairing with a device.

  You implement `decide/2` and give `{module, config}` when you pair. It gets a `Wotex.BLE.Challenge`:

  | Question | Answer |
  | --- | --- |
  | Asks for a PIN or passkey | The PIN or passkey |
  | Shows a number, or asks you to confirm | `:accept` or `:reject` |

  There is no default answer. If your function crashes, is too late or gives another answer, pairing is refused. Accepting a
  number that is only shown does not prove that a person looked at it.
  """

  alias Wotex.BLE.Challenge

  @type decision :: :accept | :reject | {:passkey, 0..999_999} | {:pin, binary()}

  @doc "Decides one typed challenge using consumer-owned policy and configuration."
  @callback decide(Challenge.t(), term()) :: decision()
end
