defmodule Wotex.Routines.Compiler do
  @moduledoc """
  Prepares a routine so that it can run.

  `compile/4` replaces every name in the source by the real Thing, Action and value, puts
  child routines in place, and lists every step that could happen. Nothing is looked up
  later. If something is missing or does not fit, you find out here and not at night when
  the routine starts.

  ## The context

  All members are required. Use an empty map or list if you have nothing for one.

  | Member | Value |
  | --- | --- |
  | `"registry"` | The contracts that are installed |
  | `"bases"` | What each installed Property or Action does |
  | `"bindings"` | Which Thing and resources each name stands for |
  | `"definitions"` | The child routines, with exact versions |
  | `"arguments"` | A value for each parameter |
  | `"compiler_basis"` | The digest of the compiler that you use |

  Child routines must not refer to each other in a circle. Both sides of a condition and
  every use of a child count towards the limits.

  ## Check a program that you saved

  | Function | Checks against |
  | --- | --- |
  | `current/4` | The context that you have now. Use this after something was installed |
  | `to_map/3` | The context inside the program |

  Both compile the source again and compare the results, so a changed program is refused
  even if its digests were changed too.
  """

  alias Wotex.Routines.{
    CompilationContext,
    Error,
    Expansion,
    Limits,
    Profile,
    Program,
    Source,
    Validation
  }

  @compiler_profile "wotex.routines.compiler@1"

  @doc "Resolves exact installed bindings and child sources, then expands every possible path."
  @spec compile(term(), term(), Profile.t(), Limits.t()) :: {:ok, Program.t()} | {:error, Error.t()}
  def compile(source, context, profile, limits) do
    with {:ok, profile} <- Profile.new(profile),
         {:ok, limits} <- Limits.new(limits),
         {:ok, source} <- Source.new(source, profile, limits),
         {:ok, context} <- CompilationContext.new(context, source, profile, limits),
         {:ok, ir} <- Expansion.build(source, context, profile, limits),
         {:ok, source_digest} <-
           Validation.hash(%{"source" => source.data, "context" => context.data}, limits),
         {:ok, ir_digest} <-
           Validation.hash(
             %{
               "source_digest" => source_digest,
               "ir" => ir,
               "profile" => profile.data,
               "compiler_profile" => @compiler_profile
             },
             limits
           ) do
      data = %{
        "format" => "wotex.routines.program@1",
        "source" => source.data,
        "context" => context.data,
        "profile" => profile.data,
        "json_limits" => limits.data,
        "compiler_profile" => @compiler_profile,
        "source_digest" => source_digest,
        "ir" => ir,
        "ir_digest" => ir_digest
      }

      with :ok <- Validation.bounded(data, limits), do: {:ok, %Program{data: data}}
    end
  end

  @doc "Regenerates complete retained inputs; caller-recomputed hashes cannot validate altered IR."
  @spec current(term(), term(), Profile.t(), Limits.t()) :: :ok | {:error, Error.t()}
  def current(program, context, profile, limits) do
    with {:ok, data} <- admit(program, limits) do
      compare(data, context, profile, limits)
    end
  end

  @doc "Revalidates a program before returning its complete data representation."
  @spec to_map(term(), Profile.t(), Limits.t()) :: {:ok, map()} | {:error, Error.t()}
  def to_map(program, profile, limits) do
    with {:ok, data} <- admit(program, limits),
         :ok <- compare(data, data["context"], profile, limits) do
      {:ok, data}
    end
  end

  defp admit(program, limits) do
    with {:ok, data, _} <- Validation.admit(program, limits, Program),
         :ok <-
           Validation.fields(
             data,
             ~w(format source context profile json_limits compiler_profile source_digest ir ir_digest)
           ) do
      {:ok, data}
    end
  end

  defp compare(data, context, profile, limits) do
    with {:ok, rebuilt} <- compile(data["source"], context, profile, limits) do
      if rebuilt.data === data, do: :ok, else: Error.refusal(:stale_or_forged_program)
    end
  end
end
