defmodule WotexContinuum.Failure do
  @moduledoc """
  Says what went wrong, as part of another message.

  Use `code` in your code; the text can change. A code has at most 256 bytes and a message at most
  4,096. Do not put passwords, stack traces or long output in the details, because the message is
  sent to others.
  """

  alias WotexContinuum.{Error, Validation}

  @enforce_keys [:code, :message]
  defstruct [:code, :message, details: %{}]

  @type t :: %__MODULE__{code: String.t(), message: String.t(), details: term()}

  @doc "Constructs portable failure details."
  @spec from_map(map() | t()) :: {:ok, t()} | {:error, Error.t()}
  def from_map(%__MODULE__{} = value), do: from_map(Map.from_struct(value))

  def from_map(data) do
    with {:ok, data} <- Validation.normalize(data, [:code, :message, :details]),
         {:ok, code} <- Validation.required(data, :code),
         {:ok, code} <- Validation.string(code, "/code", max: 256),
         {:ok, message} <- Validation.required(data, :message),
         {:ok, message} <- Validation.string(message, "/message", max: 4_096),
         {:ok, details} <- Validation.json_value(Map.get(data, :details, %{}), "/details") do
      {:ok, %__MODULE__{code: code, message: message, details: details}}
    end
  end

  @doc "Alias of `from_map/1` retained for the 0.1 constructor API."
  @spec new(map() | t()) :: {:ok, t()} | {:error, Error.t()}
  def new(data), do: from_map(data)

  @doc "Returns the wire map."
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = value) do
    %{"code" => value.code, "message" => value.message, "details" => value.details}
  end
end
