defmodule Wotex.JSONStringTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.{Error, JSON, ThingDescription, ThingModel}

  @escapes [
    ~S(\"),
    ~S(\\),
    ~S(\/),
    ~S(\b),
    ~S(\f),
    ~S(\n),
    ~S(\r),
    ~S(\t),
    ~S(\u000A),
    ~S(\uD834\uDD1E)
  ]

  test "every escape counts in a source string, including the final one" do
    for escape <- @escapes, prefix <- ["", "a", "å", "🌡", ~S(\n), ~S(\\)] do
      body = prefix <> escape
      source = ~s("#{body}")
      decoded = Jason.decode!(source)
      check_bound(source, body, decoded)
      assert :ok = JSON.validate(decoded, max_string_bytes: byte_size(decoded))
    end
  end

  test "key and value limits apply independently at each byte offset" do
    for offset <- 0..65, suffix <- [~S(\"), ~S(\\), ~S([{}]), "🌡", ~S(\u000A 🌡 \t)] do
      body = String.duplicate("x", offset) <> suffix
      key = Jason.decode!(~s("#{body}"))
      check_bound(~s({"#{body}":1}), body, %{key => 1})
      check_bound(~s(["#{body}","#{body}"]), body, [key, key])
    end
  end

  test "a long string of escapes has a lexical bound before decoding" do
    body = String.duplicate(~S(\n), 10_000)
    check_bound(~s("#{body}"), body, String.duplicate("\n", 10_000))

    assert {:error, %Error{code: :string_limit_exceeded, phase: :parse}} =
             JSON.decode(~s("#{body}), max_string_bytes: 4096)

    assert {:error, %Error{code: :invalid_json}} =
             JSON.decode(~s("#{body}), max_string_bytes: byte_size(body))
  end

  test "both aggregates enforce source spelling even when schema validation is deferred" do
    body = "room" <> ~S(\t)
    source = ~s({"title":"#{body}"})

    for aggregate <- [ThingDescription, ThingModel] do
      assert {:error, %Error{code: :string_limit_exceeded, phase: :parse, path: "/"}} =
               aggregate.parse(source, max_string_bytes: 5, validate: false)

      assert {:ok, thing} = aggregate.parse(source, max_string_bytes: 6, validate: false)
      assert aggregate.to_map(thing) == %{"title" => "room\t"}
    end
  end

  defp check_bound(source, text, expected) do
    size = byte_size(text)
    assert {:ok, ^expected} = JSON.decode(source, max_string_bytes: size)
    limit = size - 1

    assert {:error,
            %Error{
              code: :string_limit_exceeded,
              phase: :parse,
              path: "/",
              details: %{max_string_bytes: ^limit}
            }} = JSON.decode(source, max_string_bytes: limit)
  end
end
