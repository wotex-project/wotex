defmodule Wotex.Modbus.RegisterCodec.Driver do
  @moduledoc """
  Starts and shuts in the separate program that converts registers.

  There is no default implementation, because the way to limit a program depends on the
  operating system. Start one driver process for each `Wotex.Modbus.RegisterCodec.Host`.

  ## What your driver must guarantee

  - The program cannot use more memory or produce more output than allowed.
  - It has no other rights.
  - It is stopped if the host process ends, also if that is killed. This includes programs
    that it started.
  - It never touches what belongs to another driver.

  In `c:open/6`, first make sure that this driver is not in use yet and monitor both the host
  and the owner. Only then start something. All callbacks must return quickly; opening and
  closing are finished with a message.

  ## Messages to the host

  Send `{:wotex_modbus_codec, channel, event}`:

  | Event | Meaning |
  | --- | --- |
  | `:opened` | The program runs. Send this before any output |
  | `{:stdout, binary}`, `{:stderr, binary}` | Output |
  | `:exited` | The program ended |
  | `{:failed, code}` | Something went wrong |
  | `{:closed, :confirmed_local}` | Everything is stopped and released |
  | `{:closed, :unconfirmed}` | Not sure |

  Send `:confirmed_local` only if you have checked it. Never log or show the error output of
  the program; it can contain anything.
  """

  alias Wotex.Runtime.Implementation.Plan

  @typedoc "Closed failure vocabulary; callbacks never return foreign diagnostic text."
  @type failure ::
          :artifact_unverified
          | :enforcement_unavailable
          | :startup_failed
          | :codec_unavailable
          | :overloaded
          | :cleanup_unconfirmed
  @typedoc "Exact admitted references and the independently owned local driver actor."
  @type profile :: %{
          pid: pid(),
          artifact: map(),
          enforcement: map(),
          codec_contract: map()
        }
  @typedoc "Effective string-keyed C03 ceilings, including one active and zero queued calls."
  @type limits :: %{required(String.t()) => non_neg_integer()}

  @doc "Pure declaration of the already-started actor and exact deployment/enforcement."
  @callback profile(term()) :: {:ok, profile()} | {:error, :enforcement_unavailable}
  @doc "Claims custody, reverifies immutable deployment and asynchronously opens this channel."
  @callback open(pid(), pid(), reference(), Plan.t(), limits(), term()) ::
              :ok | {:error, failure()}
  @doc "Submits bounded bytes for this channel without blocking, retry or replacement."
  @callback write(reference(), binary(), term()) :: :ok | {:error, failure()}
  @doc """
  Begins cleanup within the remaining positive millisecond budget after stop.
  Report actual confirmation asynchronously. The host checks the original
  cutoff even when the remaining budget rounds up to one millisecond.
  """
  @callback close(reference(), pos_integer(), term()) :: :ok | {:error, failure()}
end
