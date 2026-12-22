defmodule Wotex.Lab.DesignSystemTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Lab.DesignSystem

  test "tokens are versioned JSON-compatible data and every theme has the same roles" do
    assert DesignSystem.version() == "0.5.0"
    tokens = DesignSystem.tokens()
    assert Enum.sort(Map.keys(tokens)) == ["contrast", "dark", "light", "system"]

    roles = for theme <- Map.values(tokens), do: Enum.sort(Map.keys(theme))
    assert length(Enum.uniq(roles)) == 1
    assert Enum.all?(hd(roles), &String.starts_with?(&1, "semantic."))
    assert {:ok, schema} = Wotex.DataSchema.new(%{"x-example:design-tokens" => tokens})
    assert Wotex.DataSchema.to_map(schema)["x-example:design-tokens"] == tokens
  end

  test "CSS is deterministic, scoped and derived from the tokens without external assets" do
    css = DesignSystem.stylesheet()
    assert css == DesignSystem.stylesheet()
    assert css =~ ".wotex-lab[data-wotex-design-system][data-wotex-theme=\"dark\"]"
    assert css =~ ".wotex-lab[data-wotex-design-system][data-wotex-theme=\"contrast\"]"
    assert css =~ ":focus-visible"
    refute css =~ ":root"
    refute css =~ "@import"
    refute css =~ "url("

    for {_, tokens} <- DesignSystem.tokens(), {name, value} <- tokens do
      variable =
        name
        |> String.replace(".", "-")
        |> String.replace(~r/([A-Z])/, "-\\1")
        |> String.downcase()

      assert css =~ "--wotex-#{variable}: #{value};"
    end
  end

  test "contract and override declarations are closed and deterministic" do
    contract = DesignSystem.contract()

    assert contract["schema_version"] == "wotex-lab-design-system/v1"

    for field <- ~w(token_digest component_registry_digest story_fixture_digest stylesheet_digest) do
      assert contract[field] =~ ~r/\Asha256:[0-9a-f]{64}\z/
    end

    assert {:ok, "--wotex-semantic-color-accent:#123456;"} =
             DesignSystem.override_style(%{"semantic.color.accent" => "#123456"})

    assert {:error, {:invalid_design_token_override, "caller"}} =
             DesignSystem.validate_overrides(%{"caller" => "#123456"})
  end

  test "an override is a CSS value of the right kind" do
    accepted = [
      {"semantic.color.text", ["#123456", "#12345678", "rgb(1 2 3 / 50%)", "oklch(0.7 0.1 200)"]},
      {"semantic.space.panel", ["1px", ".5rem", "-2em"]},
      {"semantic.radius.panel", ["4px", "50%"]},
      {"semantic.motion.panel", ["120ms", "0.2s"]}
    ]

    refused = [
      {"semantic.color.text", ["#123", "#1234567", "red", "rgb(0;0;0)", "#123456\n", 1, nil]},
      {"semantic.space.panel", ["1", "1px;", "calc(1px)", 1]},
      {"semantic.radius.panel", ["round", "4 px"]},
      {"semantic.motion.panel", ["120", "-1s", "fast"]}
    ]

    for {role, values} <- accepted, value <- values do
      assert DesignSystem.validate_overrides(%{role => value}) == {:ok, %{role => value}}
      assert {:ok, "--wotex-" <> _} = DesignSystem.override_style(%{role => value})
    end

    for {role, values} <- refused, value <- values do
      error = {:error, {:invalid_design_token_override, role}}
      assert DesignSystem.validate_overrides(%{role => value}) == error
      assert DesignSystem.override_style(%{role => value}) == error
    end
  end

  test "overrides can be a keyword list, and any other shape is an error" do
    role = "semantic.color.text"

    assert DesignSystem.validate_overrides("semantic.color.text": "#123456") ==
             {:ok, %{role => "#123456"}}

    for wrong <- [[1], [{"text", "#123456"}], nil, "semantic.color.text:#123456"] do
      assert DesignSystem.validate_overrides(wrong) ==
               {:error, {:invalid_design_token_overrides, wrong}}
    end

    for key <- [{:a, 1}, 1, nil, %{}] do
      assert {:error, {:invalid_design_token_override, _}} =
               DesignSystem.validate_overrides(%{key => "#123456"})
    end
  end

  test "text and state colors meet normal-text contrast on both neutral surfaces" do
    for theme <- ["light", "dark", "contrast"],
        surface <- ["semantic.color.canvas", "semantic.color.surface"] do
      tokens = DesignSystem.tokens()[theme]

      for foreground <-
            ~w(semantic.color.text semantic.color.muted semantic.color.success semantic.color.warning semantic.color.danger) do
        assert contrast(tokens[foreground], tokens[surface]) >= 4.5
      end

      assert contrast(tokens["semantic.color.focus"], tokens[surface]) >= 3.0
      assert contrast(tokens["semantic.color.controlBorder"], tokens[surface]) >= 3.0

      assert contrast(tokens["semantic.color.accentText"], tokens["semantic.color.accent"]) >=
               4.5
    end
  end

  defp contrast(left, right) do
    [low, high] = Enum.sort([luminance(left), luminance(right)])
    (high + 0.05) / (low + 0.05)
  end

  defp luminance("#" <> hex) do
    <<red, green, blue>> = Base.decode16!(hex, case: :mixed)
    0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
  end

  defp linear(channel) do
    value = channel / 255
    if value <= 0.04045, do: value / 12.92, else: :math.pow((value + 0.055) / 1.055, 2.4)
  end
end
