defmodule Wotex.BACnet.SegmentsStore do
  @moduledoc """
  Combines long messages that arrive in parts.

  It uses the module of BACstack 0.0.1 with at most 32 parts, and corrects one thing: if a message is refused, BACstack
  does not say that it must be cancelled, and the parts would stay in memory.
  """

  use GenServer

  alias BACnet.Stack.SegmentsStore

  @doc false
  @spec start_link(1..60_000) :: GenServer.on_start()
  def start_link(timeout) when is_integer(timeout) and timeout in 1..60_000,
    do: GenServer.start_link(__MODULE__, timeout)

  @impl GenServer
  def init(timeout),
    do: SegmentsStore.init(%{max_segments: 32, apdu_retries: 0, apdu_timeout: timeout})

  @impl GenServer
  def handle_call(message, from, state) do
    # The pinned SDK's overflow branch omits the cancellation flag Client expects.
    case SegmentsStore.handle_call(message, from, state) do
      {:reply, {:error, reason}, next} -> {:reply, {:error, reason, true}, next}
      result -> result
    end
  end

  @impl GenServer
  def handle_cast(message, state), do: SegmentsStore.handle_cast(message, state)

  @impl GenServer
  def handle_info(message, state), do: SegmentsStore.handle_info(message, state)
end
