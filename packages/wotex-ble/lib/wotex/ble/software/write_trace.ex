defmodule Wotex.BLE.Software.WriteTrace do
  @moduledoc false

  # Only the fixed ATT channel on the isolated virtual central (hci0).
  # Each of these seven small PDUs fits in one ACL packet in this fixture.
  @request <<0x61, 0x04, 0x8F, 0x22, 0x17, 0xA1>>
  @command <<0x61, 0x04, 0x8F, 0x22, 0x17, 0xB2>>
  @tx 4
  @rx 5
  @limit 32 * 1_024 * 1_024
  @refused {:error, :invalid_write_trace}

  @doc "Reads the bounded guest file and binds the counts to the digest of the bytes checked."
  @spec read(String.t()) :: {:ok, map()} | {:error, :invalid_write_trace}
  def read(directory) do
    path = Path.join(directory, "wire.btsnoop")

    with {:ok, %File.Stat{type: :regular, links: 1, size: size}} when size in 1..@limit <-
           File.lstat(path),
         {:ok, {:ok, bytes}} when byte_size(bytes) == size <-
           File.open(path, [:read, :binary, :raw], &:file.read(&1, size + 1)),
         {:ok, counts} <- verify(bytes) do
      digest = Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
      {:ok, %{counts: counts, digest: digest}}
    else
      _ -> @refused
    end
  end

  @doc "Requires exactly one complete paired-write sequence on the virtual central connection."
  @spec verify(term()) :: {:ok, %{String.t() => 1 | 2}} | {:error, :invalid_write_trace}
  def verify(<<"btsnoop", 0, 1::32, 2001::32, rest::binary>> = bytes)
      when byte_size(bytes) <= @limit,
      do: records(rest, 200_000, :before)

  def verify(_), do: @refused

  defp records(<<>>, _, :done),
    do: {:ok, %{"requests" => 1, "responses" => 1, "commands" => 1, "readbacks" => 2}}

  defp records(
         <<size::32, size::32, flags::32, 0::32, _::64, packet::binary-size(size), rest::binary>>,
         left,
         state
       )
       when left > 0 and size <= 65_535 do
    case advance(flags, packet, state) do
      :invalid -> @refused
      next -> records(rest, left - 1, next)
    end
  end

  defp records(_, _, _), do: @refused

  # A disconnected link number can be reused by a different connection.
  defp advance(3, <<0x05, 4, 0, link::little-16, _>>, {link, _}), do: :invalid

  defp advance(direction, <<header::little-16, size::little-16, data::binary-size(size)>>, state)
       when direction in [@tx, @rx] do
    link = Bitwise.band(header, 0x0FFF)
    boundary = Bitwise.bsr(header, 12)

    case data do
      <<n::little-16, 4::little-16, att::binary-size(n)>>
      when (direction == @tx and boundary == 0) or (direction == @rx and boundary == 2) ->
        observe(link, direction, att, state)

      _ ->
        unrelated(link, data, state)
    end
  end

  defp advance(direction, _, _) when direction in [@tx, @rx], do: :invalid
  defp advance(_, _, state), do: state

  defp observe(link, @tx, <<0x12, attr::little-16, @request::binary>>, :before) when attr > 0 do
    read = {@tx, <<0x0A, attr::little-16>>}

    {link,
     [
       {@rx, <<0x13>>},
       read,
       {@rx, <<0x0B, @request::binary>>},
       {@tx, <<0x52, attr::little-16, @command::binary>>},
       read,
       {@rx, <<0x0B, @command::binary>>}
     ]}
  end

  defp observe(link, direction, att, {link, [{direction, att}]}), do: :done

  defp observe(link, direction, att, {link, [{direction, att} | more]}),
    do: {link, more}

  defp observe(link, _, att, state), do: unrelated(link, att, state)

  # No intervening packets on this link, and no marker on any other
  # connection or outside the observation window.
  defp unrelated(link, _, {link, _}), do: :invalid

  defp unrelated(_, data, state) when byte_size(data) < byte_size(@request), do: state

  defp unrelated(_, data, state) do
    # Match the two short literals directly. Compiling a multi-pattern
    # matcher for every unrelated ACL packet dominates trace verification.
    if :binary.match(data, @request) == :nomatch and :binary.match(data, @command) == :nomatch,
      do: state,
      else: :invalid
  end
end
