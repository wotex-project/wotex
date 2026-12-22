defmodule Mix.Tasks.Wotex.Profiles.Finalize do
  @shortdoc "Finalize a profile draft against an explicit contract"
  @moduledoc """
  Finishes a profile draft and writes the result to a file.

      mix wotex.profiles.finalize --contract contract.json --candidate draft.json --output profile.json

  | Option | File |
  | --- | --- |
  | `--contract` | What the author may use; see `Wotex.Profiles.Contract` |
  | `--candidate` | The draft |
  | `--output` | The finished profile. An existing file is replaced |

  All three are required. The output file is written only if the draft is correct. The task
  prints JSON with the digests, or a report with what is wrong.

  | Exit status | Meaning |
  | --- | --- |
  | 0 | Written |
  | 1 | The draft is not correct |
  | 2 | The task could not run, for example because a file is missing |
  """
  use Mix.Task
  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(arguments) do
    {status, bytes} = Wotex.Profiles.CLI.execute(:finalize, arguments)
    IO.write([bytes, "\n"])
    if status != 0, do: System.halt(status)
    :ok
  end
end
