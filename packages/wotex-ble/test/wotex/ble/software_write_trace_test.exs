Code.require_file("../../support/virtual_writes.exs", __DIR__)

defmodule Wotex.BLE.SoftwareWriteTraceTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.BLE.Software.WriteTrace
  alias Wotex.BLE.VirtualWrites, as: V

  @refused {:error, :invalid_write_trace}

  test "counts one request, one response, one command and two reads on the selected link" do
    other = for {flag, bytes} <- V.packets(), do: {flag + 65_536, bytes}
    capture = V.trace(other ++ [{3, <<1, 0>>}] ++ V.packets() ++ other)
    assert {:ok, counts} = WriteTrace.verify(capture)
    assert counts == %{"requests" => 1, "responses" => 1, "commands" => 1, "readbacks" => 2}
    assert @refused == WriteTrace.verify(V.trace(other))
    assert @refused == WriteTrace.verify(V.trace(V.packets() ++ V.packets()))
  end

  test "all truncated prefixes, wrong file kinds, dropped or oversized records fail" do
    trace = V.trace()

    for n <- 0..(byte_size(trace) - 1) do
      assert @refused == WriteTrace.verify(binary_part(trace, 0, n))
    end

    for n <- [0, 11, 15, 19, 23, 31, 42, 44, 46, 48, 49, 50] do
      assert @refused == WriteTrace.verify(changed(trace, n))
    end

    header = binary_part(trace, 0, 16)
    empty = <<0::64, 3::32, 0::96>>
    assert @refused == WriteTrace.verify(trace <> :binary.copy(empty, 199_994))

    assert @refused ==
             WriteTrace.verify(
               header <>
                 <<65_536::32, 65_536::32, 0::128>> <>
                 :binary.copy(<<0>>, 65_536) <> binary_part(trace, 16, byte_size(trace) - 16)
             )

    assert @refused == WriteTrace.verify(nil)
  end

  test "every packet belongs to the same immutable transaction" do
    packets = V.packets()

    for {{direction, packet}, index} <- Enum.with_index(packets) do
      assert @refused == WriteTrace.verify(V.trace(List.delete_at(packets, index)))

      assert @refused ==
               WriteTrace.verify(V.trace(List.insert_at(packets, index, {direction, packet})))

      for change <- [
            {9 - direction, packet},
            {direction, changed(packet, 0)},
            {direction, changed(packet, 2)},
            {direction, changed(packet, 4)},
            {direction, changed(packet, 6)},
            {direction, changed(packet, 8)},
            {direction, changed(packet, byte_size(packet) - 1)}
          ] do
        assert @refused == WriteTrace.verify(V.trace(List.replace_at(packets, index, change)))
      end
    end

    for inserted <- [
          {5, Base.decode16!("012005000100040013")},
          {3, Base.decode16!("050400010013")},
          {4, Base.decode16!("0110010000")}
        ] do
      assert @refused == WriteTrace.verify(V.trace(List.insert_at(packets, 5, inserted)))
    end
  end

  @tag :tmp_dir
  test "only a bounded regular guest file can supply packet evidence", %{tmp_dir: root} do
    path = Path.join(root, "wire.btsnoop")
    assert @refused == WriteTrace.read(root)
    File.write!(path, V.trace())
    assert {:ok, _} = WriteTrace.read(root)
    File.rename!(path, path <> "-original")
    File.ln_s!(path <> "-original", path)
    assert @refused == WriteTrace.read(root)
    File.rm!(path)

    File.open!(path, [:write], fn io ->
      {:ok, _} = :file.position(io, 32 * 1_024 * 1_024)
      IO.binwrite(io, <<1>>)
    end)

    assert @refused == WriteTrace.read(root)
  end

  defp changed(bytes, index) do
    <<before::binary-size(^index), byte, after_byte::binary>> = bytes
    <<before::binary, Bitwise.bxor(byte, 1), after_byte::binary>>
  end
end
