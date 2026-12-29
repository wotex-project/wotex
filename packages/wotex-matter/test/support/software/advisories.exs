Code.require_file("manifest.exs", __DIR__)

defmodule Wotex.Matter.SoftwareAdvisories do
  @moduledoc false

  alias Wotex.Matter.SoftwareManifest

  # An advisory fails the build unless the caller sets this variable to "warn".
  # A lookup that did not answer for every source fails under both policies.
  @variable "WOTEX_ADVISORIES"
  @identifier ~r/\A[A-Za-z0-9][A-Za-z0-9._:-]{0,127}\z/

  @type policy :: :fail | :warn
  @type finding :: %{String.t() => String.t()}

  @spec policy!(String.t() | nil) :: policy()
  def policy!(value \\ System.get_env(@variable))
  def policy!(nil), do: :fail
  def policy!("warn"), do: :warn
  def policy!(_), do: fail(:native_advisory_policy)

  @doc "Reads an OSV batch answer. `sources` holds each query's name and revision, in order."
  @spec findings!(binary(), [{String.t(), String.t()}]) :: [finding()]
  def findings!(response, sources) do
    with {:ok, %{"results" => results}} when is_list(results) <- Jason.decode(response),
         true <- length(results) == length(sources) do
      sources
      |> Enum.zip(results)
      |> Enum.flat_map(fn {source, result} -> source_findings!(source, result) end)
    else
      _ -> fail(:native_advisory_lookup)
    end
  end

  @doc "Prints every finding, then fails unless the policy only warns."
  @spec admit!([finding()], policy(), boolean()) :: :ok
  def admit!(findings, policy, annotate? \\ System.get_env("GITHUB_ACTIONS") == "true") do
    Enum.each(findings, &report(&1, policy == :warn and annotate?))
    if findings != [] and policy == :fail, do: fail(:native_advisory_failure)
    :ok
  end

  @doc "The advisory result a build records. Only a build without findings has passed."
  @spec result([finding()]) :: String.t()
  def result([]), do: "passed"
  def result([_ | _]), do: "advisories"

  @doc "Applies the policy to the findings a finished workspace recorded."
  @spec verify!(String.t(), policy()) :: :ok
  def verify!(workspace, policy) do
    native = SoftwareManifest.read(Path.join(workspace, "native-manifest.json"))
    admit!(native["advisories"] || [], policy)
  end

  defp source_findings!(_, result) when result == %{}, do: []

  defp source_findings!({name, revision}, %{"vulns" => vulnerabilities} = result)
       when is_list(vulnerabilities) do
    # A page token without a finding means that OSV has not finished its answer.
    if vulnerabilities == [] and Map.has_key?(result, "next_page_token"),
      do: fail(:native_advisory_lookup)

    Enum.map(vulnerabilities, fn vulnerability ->
      %{"source" => name, "revision" => revision, "id" => identifier!(vulnerability)}
    end)
  end

  defp source_findings!(_, _), do: fail(:native_advisory_lookup)

  # Identifiers come from the service and reach the terminal and CI commands.
  defp identifier!(%{"id" => id}) when is_binary(id) do
    if Regex.match?(@identifier, id), do: id, else: fail(:native_advisory_lookup)
  end

  defp identifier!(_), do: fail(:native_advisory_lookup)

  defp report(%{"source" => source, "revision" => revision, "id" => id}, annotate?) do
    text = "#{source} #{revision}: #{id} (https://osv.dev/vulnerability/#{id})"

    if annotate?,
      do: Mix.shell().info("::warning title=Native source advisory::" <> text),
      else: Mix.shell().error("Native source advisory: " <> text)
  end

  defp fail(reason), do: Mix.raise(Atom.to_string(reason))
end
