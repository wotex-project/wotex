defmodule Wotex.Directory.Context do
  @moduledoc """
  Says who makes a request, and carries your own data to your modules.

  | Value | Goes to |
  | --- | --- |
  | `principal` | `Wotex.Directory.Authorization`. Required; anything except `nil` |
  | `authorization` | `Wotex.Directory.Authorization`, for example roles |
  | `repository` | `Wotex.Directory.Repository`, for example a transaction or tenant |

  The directory passes them on and does not look inside. `new/2` returns an error for an unknown option and
  `new!/2` raises one.
  """

  alias Wotex.Directory.Error

  @enforce_keys [:principal]
  defstruct [:principal, authorization: nil, repository: nil]

  @type t :: %__MODULE__{
          principal: term(),
          authorization: term(),
          repository: term()
        }

  @spec new(term(), keyword()) :: {:ok, t()} | {:error, Error.t()}
  @doc "Makes the context of a request: who asks, and what your ports need to know."
  def new(principal, options \\ [])

  def new(nil, _), do: {:error, Error.new(:invalid_context, :validation, :service)}

  def new(principal, options) when is_list(options) do
    allowed = [:authorization, :repository]

    if Keyword.keyword?(options) and Enum.all?(Keyword.keys(options), &(&1 in allowed)) do
      {:ok,
       %__MODULE__{
         principal: principal,
         authorization: Keyword.get(options, :authorization),
         repository: Keyword.get(options, :repository)
       }}
    else
      {:error, Error.new(:invalid_context, :validation, :service)}
    end
  end

  def new(_, _), do: {:error, Error.new(:invalid_context, :validation, :service)}

  @spec new!(term(), keyword()) :: t()
  @doc "Builds a request context or raises the returned typed error."
  def new!(principal, options \\ []) do
    case new(principal, options) do
      {:ok, context} -> context
      {:error, error} -> raise error
    end
  end

  @spec valid?(term()) :: boolean()
  @doc "Reports whether a term is a request context with a non-nil principal."
  def valid?(%__MODULE__{principal: principal}), do: not is_nil(principal)
  def valid?(_), do: false
end
