defmodule Wotex.Binding.MQTT.TopicTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Binding.MQTT.{Error, Topic}

  test "accepts MQTT Topic Names without normalization" do
    for name <- ["things/value", "/", "/leading", "trailing/", "with space"] do
      assert :ok = Topic.validate_name(name)
    end
  end

  test "rejects invalid Topic Names" do
    for {name, code} <- [
          {nil, :invalid_topic_name},
          {"", :invalid_topic_name},
          {"things/+", :topic_name_contains_wildcard},
          {"things/#", :topic_name_contains_wildcard},
          {"bad\0name", :invalid_topic_name},
          {<<255>>, :invalid_topic_name},
          {String.duplicate("a", 65_536), :invalid_topic_name}
        ] do
      assert {:error, %Error{code: ^code}} = Topic.validate_name(name)
    end
  end

  test "accepts valid Topic Filters and shared subscription syntax" do
    for filter <- [
          "things/value",
          "things/+",
          "things/+/value",
          "things/#",
          "#",
          "+",
          "/+/",
          "$share/readers/things/+/value"
        ] do
      assert :ok = Topic.validate_filter(filter)
    end
  end

  test "rejects malformed Topic Filter wildcards and shared syntax" do
    for {filter, code} <- [
          {"", :invalid_topic_filter},
          {nil, :invalid_topic_filter},
          {"things/#/value", :invalid_topic_filter_wildcard},
          {"things/value#", :invalid_topic_filter_wildcard},
          {"things/va+lue", :invalid_topic_filter_wildcard},
          {"$share//things/#", :invalid_shared_topic_filter},
          {"$share/readers", :invalid_shared_topic_filter},
          {"$share/rea+ders/things/#", :invalid_shared_topic_filter}
        ] do
      assert {:error, %Error{code: ^code}} = Topic.validate_filter(filter)
    end
  end

  test "normalizes one filter or an ordered list" do
    assert {:ok, ["things/#"]} = Topic.normalize_filters("things/#")
    assert {:ok, ["things/+", "events/#"]} = Topic.normalize_filters(["things/+", "events/#"])
    assert {:error, %Error{code: :invalid_topic_filters}} = Topic.normalize_filters([])

    assert {:error, %Error{code: :invalid_topic_filter_wildcard}} =
             Topic.normalize_filters(["things/+value"])
  end

  test "matches filters by MQTT topic levels" do
    assert Topic.matches?("things/value", "things/value")
    assert Topic.matches?("things/+", "things/value")
    assert Topic.matches?("things/#", "things")
    assert Topic.matches?("things/#", "things/value/next")
    assert Topic.matches?("$share/readers/things/+", "things/value")
    refute Topic.matches?("things/+", "things/value/next")
    refute Topic.matches?("+/value", "$system/value")
    refute Topic.matches?("bad+filter", "things/value")
    refute Topic.matches?("things/#", "things/+value")
  end

  test "WBM01-T1 rejects an improper tail at the first unconsumed entry" do
    for count <- [1, 256] do
      valid = List.duplicate("things/+", count)
      assert {:ok, ^valid} = Topic.normalize_filters(valid)

      for tail <- [:missing, "private-value", %{}] do
        assert {:error,
                %Error{code: :invalid_topic_filters, phase: :topic, class: :protocol} = error} =
                 Topic.normalize_filters(valid ++ tail)

        assert error.details == %{}
        refute inspect(error) =~ "private-value"
      end
    end

    assert {:error, %Error{code: :invalid_topic_filter_wildcard}} =
             Topic.normalize_filters(["bad+" | :missing])

    unread = [<<255>> | :missing]

    assert {:error, %Error{code: :too_many_topic_filters}} =
             Topic.normalize_filters(List.duplicate("things", 256) ++ unread)
  end

  test "WBM01-T2 checks the byte limit before decoding or looking for wildcards" do
    at_limit = String.duplicate("ñ", 32_767) <> <<255>>
    over = at_limit <> "#"

    for {check, code} <- [
          {&Topic.validate_name/1, :invalid_topic_name},
          {&Topic.validate_filter/1, :invalid_topic_filter}
        ] do
      assert {:error, %Error{code: ^code, details: details}} = check.(at_limit)
      assert details == %{}
      assert {:error, %Error{code: ^code, details: %{max_bytes: 65_535}}} = check.(over)
    end

    refute Topic.matches?(over, "anything")
    refute Topic.matches?("#", over)
  end

  test "WBM01-T2 compares a full string of separators and every single-level wildcard" do
    separators = String.duplicate("/", 65_535)
    wildcards = String.duplicate("+/", 32_767) <> "+"
    assert Topic.matches?(separators, separators)
    refute Topic.matches?(separators, separators <> "/")
    assert Topic.matches?(wildcards, String.duplicate("/", 32_767))
    refute Topic.matches?(wildcards, String.duplicate("/", 32_766))

    assert Topic.matches?(
             "$share/r/" <> String.duplicate("a", 65_526),
             String.duplicate("a", 65_526)
           )

    assert Topic.matches?(String.duplicate("/", 65_534) <> "#", separators)
    refute Topic.matches?(String.duplicate("/", 65_533) <> "#/", separators)
  end

  test "WBM01-T2 advances across short and long levels after a wildcard" do
    for length <- [7, 8, 9, 127, 65_531] do
      level = String.duplicate("x", length)
      assert Topic.matches?("+/z", level <> "/z")
      assert Topic.matches?("+/" <> level <> "/#", "a/" <> level)
      assert Topic.matches?("+/" <> level <> "/+", "a/" <> level <> "/")
      refute Topic.matches?("+/" <> level <> "/+", "a/" <> level)
      refute Topic.matches?("+/" <> level, "a/" <> level <> "/")
      refute Topic.matches?("+", level <> "/z")
    end
  end

  test "empty levels, parent matches and reserved roots agree with a level-based reference" do
    literals = ["", "a", "$system", "å", "a\u030A"]
    levels = ["+" | literals]

    filters =
      for a <- levels, b <- levels, last <- ["#" | levels], do: Enum.join([a, b, last], "/")

    names = for a <- literals, b <- literals, do: a <> "/" <> b

    for filter <- ["#", "+", "/#", "+/#", "$system/#", "a/+", "a/+/#" | filters],
        name <- ["a", "$system", "å", "a\u030A", "a/b/c", "//", "a//å", "a/b/c/d" | names] do
      expected = reference_match?(filter, name)
      assert Topic.matches?(filter, name) == expected
      assert Topic.matches?("$share/readers/" <> filter, name) == expected
    end
  end

  defp reference_match?(filter, name) do
    parts = String.split(filter, "/")
    levels = String.split(name, "/")
    rest? = List.last(parts) == "#"
    fixed = if rest?, do: Enum.drop(parts, -1), else: parts

    not (hd(parts) in ["#", "+"] and String.starts_with?(name, "$")) and
      (length(levels) == length(fixed) or (rest? and length(levels) > length(fixed))) and
      Enum.zip(fixed, levels) |> Enum.all?(fn {pattern, value} -> pattern in ["+", value] end)
  end
end
