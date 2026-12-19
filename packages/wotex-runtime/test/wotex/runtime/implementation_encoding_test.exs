defmodule Wotex.Runtime.ImplementationEncodingTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Runtime.Implementation.JSON

  @digest Path.expand("../../support/implementation_json_vectors.sha256", __DIR__)
  @parts {"", "🧭", "U\u2028", "é", "x", "/", "\\", "\n", "\"", "漢", "\u{10000}", "\uFFFD", "\uE001",
          String.duplicate("z", 90), "αα", "🙂z\tሴ"}
  @safe 9_007_199_254_740_991

  test "all 4,096 canonical encodings match the independent ordered corpus digest" do
    # The Python producer uses UTF-16BE key ordering and one LF per encoded value.
    result =
      0..4095
      |> Enum.reduce(:crypto.hash_init(:sha256), fn index, state ->
        value = row(index)
        assert {:ok, bytes} = JSON.encode(value), "case #{index}"
        assert {:ok, ^value} = JSON.decode(bytes)
        assert {:ok, ^bytes} = JSON.encode(value, %{bytes: byte_size(bytes)})
        assert {:error, :limit_exceeded} = JSON.encode(value, %{bytes: byte_size(bytes) - 1})
        assert {:ok, digest} = JSON.digest(value)
        assert digest == Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
        :crypto.hash_update(state, [bytes, "\n"])
      end)
      |> :crypto.hash_final()
      |> Base.encode16(case: :lower)

    assert result <> "\n" == File.read!(@digest)
  end

  test "key size is checked before conversion and counts UTF-8 bytes" do
    for {char, count} <- [{"a", 4096}, {"é", 2048}, {"😀", 1024}] do
      key = String.duplicate(char, count)
      assert byte_size(key) == 4096
      assert {:ok, encoded} = JSON.encode(%{key => 1})
      assert encoded == "{\"" <> key <> "\":1}"
      assert {:error, :limit_exceeded} = JSON.encode(%{(key <> "x") => 1})
    end
  end

  test "canonical runs preserve every control escape and count encoded bytes exactly" do
    controls = :erlang.list_to_binary(Enum.to_list(0..31))

    escaped =
      ~S(\u0000\u0001\u0002\u0003\u0004\u0005\u0006\u0007\b\t\n\u000b\f\r\u000e\u000f) <>
        ~S(\u0010\u0011\u0012\u0013\u0014\u0015\u0016\u0017\u0018\u0019\u001a\u001b) <>
        ~S(\u001c\u001d\u001e\u001f)

    for prefix <- ["", "💡", "à/日", String.duplicate("z", 4000)],
        suffix <- ["", "🙂", "\u2028ok"] do
      value = prefix <> controls <> "\"\\" <> suffix
      encoded = "\"" <> prefix <> escaped <> ~S(\"\\) <> suffix <> "\""
      size = byte_size(encoded)
      assert {:ok, ^encoded} = JSON.encode(value, %{bytes: size})
      assert {:error, :limit_exceeded} = JSON.encode(value, %{bytes: size - 1})
      assert {:ok, ^value} = JSON.decode(encoded)

      object = "{" <> encoded <> ":" <> encoded <> "}"
      assert {:ok, ^object} = JSON.encode(%{value => value})
      assert {:ok, digest} = JSON.digest(%{value => value})
      assert digest == Base.encode16(:crypto.hash(:sha256, object), case: :lower)
    end

    assert {:error, :invalid_descriptor} = JSON.encode(<<34, 255>>)
    assert {:error, :invalid_descriptor} = JSON.encode(%{<<92, 255>> => ""})
    assert {:ok, ~S("\\u001A")} = JSON.encode("\\u001A")
  end

  defp row(index) do
    head = elem(@parts, rem(index, 16))
    tail = elem(@parts, rem(div(index, 16), 16))
    control = div(index, 256)
    key = head <> <<control, 31 - control>> <> tail

    reversed =
      key
      |> String.codepoints()
      |> Enum.reverse()
      |> IO.iodata_to_binary()

    %{
      key => [tail, @safe, -@safe, nil, false, index, true, reversed],
      "\uE001" => "\\u000B",
      "\u{10000}" => "A",
      "A" => %{key => head, "\"" => tail}
    }
  end
end
