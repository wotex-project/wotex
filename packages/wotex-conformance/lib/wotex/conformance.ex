defmodule Wotex.Conformance do
  @moduledoc """
  Runs W3C Web of Things test cases against a library and reports the results.

  | Step | Use |
  | --- | --- |
  | Load the test cases | `load_corpus/1` |
  | Name the library file to test | `Wotex.Conformance.Subject` |
  | Say how to start your adapter | `Wotex.Conformance.Target.External` |
  | Run the cases | `run/4` |
  | Read or save the result | `Wotex.Conformance.Report` |

  The tested library runs in its own program, so it does not become a dependency. That
  program never receives the expected answers.

  A report is about one file, these cases and this environment. It does not certify the
  library or prove that it works with others.
  """

  alias Wotex.Conformance.{Corpus, Report, Runner, Subject}

  @doc "Loads a content-addressed vector corpus."
  @spec load_corpus(Path.t()) :: {:ok, Corpus.t()} | {:error, Wotex.Conformance.Error.t()}
  defdelegate load_corpus(path), to: Corpus, as: :load

  @doc "Runs a verified corpus against an immutable subject artifact."
  @spec run(Corpus.t(), Subject.t(), term(), keyword()) ::
          {:ok, Report.t()} | {:error, Wotex.Conformance.Error.t()}
  defdelegate run(corpus, subject, target, options), to: Runner
end
