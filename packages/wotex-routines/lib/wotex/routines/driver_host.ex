defmodule Wotex.Routines.DriverHost do
  @moduledoc """
  Your side of `Wotex.Routines.Driver`: storage, facts, permissions and sending.

  The driver only calls you when something may have to be done. For each call:

  1. Read the active routines, the facts and the time.
  2. Calculate the result with `Wotex.Routines.Kernel`.
  3. In **one** transaction, check again that the routine, the permissions and the versions are still the same, and save the
     run with all results, also the refused ones.
  4. Before you send an Action, check again and save that you are going to send it. Send it only after that is saved.

  If your application stops between saving and sending, you do not know whether the Action was done. Do not send it again;
  record it as unknown.

  The reason of a call does not say which run it is about, and gives no permission. Return `:ok` when you are done, within the
  time that you get. If you start other programs, you must also stop them.
  """

  @type cause :: :manual | :basis_changed | :poll
  @type budget :: %{work_timeout_ms: pos_integer()}
  @callback wakeup(term(), cause(), budget()) :: :ok | {:error, atom()}
end
