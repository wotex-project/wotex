defmodule Mix.Tasks.Wotex.Profiles.Validate do
  @shortdoc "Validate a profile bundle against an explicit contract"
  @moduledoc """
  Checks a profile and prints a report as JSON.

      mix wotex.profiles.validate --contract contract.json --candidate profile.json

  | Option | File |
  | --- | --- |
  | `--contract` | What the author may use; see `Wotex.Profiles.Contract` |
  | `--candidate` | The profile |
  | `--capture` | Optional. What was read from a device, to see whether the profile fits it |

  | Exit status | Meaning |
  | --- | --- |
  | 0 | The profile can be used |
  | 1 | It cannot; the report says why |
  | 2 | The task could not run, for example because a file is missing |
  """
  use Mix.Task
  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(arguments) do
    {status, bytes} = Wotex.Profiles.CLI.execute(:validate, arguments)
    IO.write([bytes, "\n"])
    if status != 0, do: System.halt(status)
    :ok
  end
end
