defmodule Wotex.Streams.Admission do
  @moduledoc false

  alias Wotex.Streams.{Binding, Descriptor, Schema, Status}

  @keys ~w(descriptor limits owner producer receiver binding profile clock clock_epoch guard basis lease_ms initial_status next_epochs restart)a
  @operations ~w(close open pause resume start status stop)
  @flags ~w(configuration discontinuity end keyframe)

  @doc false
  @spec check(term()) :: :ok | {:error, Wotex.Streams.error()}
  def check(options) do
    with true <- fields?(options, @keys),
         {:ok, _} <- Descriptor.new(options.descriptor, options.limits),
         {:ok, _} <- Status.new(options.initial_status, options.descriptor, options.limits),
         true <- configuration?(options),
         true <- template?(options.initial_status) do
      with :ok <- profile(options),
           :ok <- Wotex.Streams.LiveCamera.check(options),
           :ok <- Wotex.Streams.RTP.check(options),
           :ok <- Wotex.Streams.WebRTC.check(options),
           do: Wotex.Streams.Sendspin.check(options)
    else
      _ -> Schema.error("invalid_input")
    end
  end

  defp configuration?(o) do
    o.restart == :temporary and is_function(o.next_epochs, 1) and is_function(o.clock, 0) and
      is_function(o.guard, 1) and is_binary(o.basis) and byte_size(o.basis) in 1..128 and
      is_binary(o.clock_epoch) and Regex.match?(~r/\A[0-9a-f]{32}\z/, o.clock_epoch) and
      is_integer(o.lease_ms) and o.lease_ms in 1..o.limits["max_lease_ms"] and
      Enum.all?([o.owner, o.producer, o.receiver], &local?/1)
  end

  defp local?(pid), do: is_pid(pid) and node(pid) == node() and Process.alive?(pid)

  defp template?(s) do
    s["state"] == "ready" and is_nil(s["error"]) and Enum.all?(s["streams"], &empty?/1)
  end

  defp empty?(s) do
    s["queued_bytes"] == 0 and s["delivery"] == "not_established" and
      s["continuity"] == "unknown" and is_nil(s["last_sequence"]) and
      is_nil(s["clock_correlation_ref"]) and
      s["remote_tail"] == %{"bound_us" => nil, "ownership" => "unknown"} and
      Enum.all?(~w(accepted_bytes duplicate_frames lost_frames), &(s[&1] == "0"))
  end

  defp profile(%{binding: {module, _}, profile: p, descriptor: d}) when is_atom(module) do
    if fields?(p, [:descriptor, :operations, :flags]) and p.descriptor === d and
         subset?(p.operations, @operations) and subset?(p.flags, @flags) and
         "open" in p.operations and "close" in p.operations and Code.ensure_loaded?(module) and
         Enum.all?(Binding.behaviour_info(:callbacks), fn {f, n} ->
           function_exported?(module, f, n)
         end),
       do: :ok,
       else: Schema.error("unsupported_profile")
  end

  defp profile(_), do: Schema.error("unsupported_profile")

  defp fields?(input, keys) do
    is_map(input) and map_size(input) == length(keys) and Enum.all?(keys, &Map.has_key?(input, &1))
  end

  defp subset?([], _), do: true
  defp subset?([value | rest], [value | tail]), do: subset?(rest, tail)
  defp subset?([_ | _] = values, [_ | tail]), do: subset?(values, tail)
  defp subset?(_, _), do: false
end
