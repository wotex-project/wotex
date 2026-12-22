defmodule Wotex.Profiles.Draft do
  @moduledoc """
  Finishes a profile that someone wrote by hand.

  In a draft, the parts refer to each other by a local name. `finalize/2` replaces these names by
  digests and checks the result. It returns a `Wotex.Profiles.Finalized`, or a report that says
  what is wrong. Missing facts are never guessed.

  `mix wotex.profiles.finalize` does the same for a file.
  """

  alias Wotex.Profiles.{
    AuthoringCandidate,
    Envelope,
    Error,
    Finalized,
    Finalizer,
    Grammar,
    ValidationReport
  }

  @doc """
  Finds everything the draft refers to and writes the finished profile. That does not approve
  it.
  """
  @spec finalize(term(), term()) ::
          {:ok, Finalized.t() | ValidationReport.t()} | {:error, Error.t()}
  def finalize(bytes, contract) do
    case AuthoringCandidate.prepare(bytes, contract, "draft", "not_supplied") do
      {:ok, data, contract, remaining} -> finalize(data, bytes, contract, remaining)
      {:report, report} -> {:ok, report}
      error -> error
    end
  end

  defp finalize(data, bytes, contract, remaining) do
    with {:ok, bundle, _} <- Finalizer.resolve(data, contract.data, remaining, true),
         {:ok, encoded} <- Envelope.encode(bundle),
         true <- byte_size(encoded) <= contract.data["limits"]["max_bundle_bytes"] do
      {:ok,
       %Finalized{
         bundle_bytes: encoded,
         draft_sha256: Grammar.hash(bytes),
         bundle_sha256: Grammar.hash(encoded),
         contract_sha256: contract.sha256
       }}
    else
      false ->
        Error.refusal(:input_limit)

      {:error, %Error{code: code}} = error
      when code in [:input_limit, :numeric_limit, :report_limit] ->
        error

      {:error, error} ->
        case AuthoringCandidate.invalid(bytes, contract, :semantic, error, "not_supplied") do
          {:report, report} -> {:ok, report}
          error -> error
        end
    end
  end
end
