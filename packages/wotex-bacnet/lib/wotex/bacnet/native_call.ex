defmodule Wotex.BACnet.NativeCall do
  @moduledoc """
  Keeps one time limit for a request, from the call to the result.

  If the time is already over, nothing is sent. If an answer comes too late, it is an error; for a write, the effect
  is then unknown. Your own `Wotex.BACnet.Client` gets the time that is left, but is not stopped.
  """

  alias Wotex.BACnet.{Error, PortCall, Session}

  @doc false
  @spec invoke(Session.t(), :request | :read_properties, term(), integer()) ::
          {:ok, term()} | {:error, Error.t()} | {:not_started, Error.t()}
  def invoke(session, operation, request, deadline) do
    remaining = deadline - System.monotonic_time(:millisecond)

    if remaining > 0 do
      session
      |> dispatch(operation, request, deadline, remaining)
      |> finish(request, deadline)
    else
      {:not_started, Error.new(:deadline_exceeded)}
    end
  end

  defp dispatch(%{client: client, handle: handle}, operation, request, deadline, _)
       when client in [Wotex.BACnet.BACstack, Wotex.BACnet.IPv4] do
    function = if operation == :request, do: :request_deadline, else: :read_properties_deadline
    PortCall.invoke(client, function, [handle, request, deadline])
  end

  defp dispatch(session, :request, request, _, remaining),
    do: PortCall.invoke(session.client, :request, [session.handle, request, remaining])

  defp dispatch(session, :read_properties, requests, _, remaining),
    do: PortCall.optional(session.client, :read_properties, [session.handle, requests, remaining])

  defp finish({:ok, _} = result, requests, _) when is_list(requests), do: result

  defp finish({:ok, _} = result, request, deadline) do
    if System.monotonic_time(:millisecond) < deadline do
      result
    else
      effect = if match?(%{type: :write_property}, request), do: :unknown, else: :none
      {:error, Error.with_effect(Error.new(:deadline_exceeded), effect)}
    end
  end

  defp finish({:error, _} = error, _, _), do: error
end
