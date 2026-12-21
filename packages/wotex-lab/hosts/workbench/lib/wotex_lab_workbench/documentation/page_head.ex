defmodule WotexLabWorkbench.Documentation.PageHead do
  @moduledoc "Document identity shared by the public Workbench and static documentation reader."

  @type t :: %{title: String.t(), lang: String.t(), dir: String.t()}

  @doc "Names the article, its owner and the site before any browser script runs."
  @spec build(map() | nil, map() | nil) :: t()
  def build(nil, nil), do: head("Documentation unavailable · WoTEx documentation", "en")
  def build(nil, site), do: head("Page not found · " <> site.title, "en")

  def build(page, site) do
    title =
      [page.title, owner(page), site.title]
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq_by(&String.downcase/1)
      |> Enum.join(" · ")

    head(title, page.locale)
  end

  defp owner(%{metadata: %{"api_member" => %{"module" => module, "kind" => kind}}}),
    do: "#{kind} in #{module}"

  defp owner(%{kind: "guide", metadata: %{"source" => source}}) when source != "family-docs",
    do: source

  defp owner(%{kind: "module"}), do: "module"
  defp owner(_), do: nil

  defp head(title, locale) do
    [language | _] = String.split(locale, "-", parts: 2)
    direction = if String.downcase(language) in ["ar", "fa", "he", "ur"], do: "rtl", else: "ltr"
    %{title: title, lang: locale, dir: direction}
  end
end
