defmodule Wotex.BACnet.PortCall do
  @moduledoc """
  Calls a `Wotex.BACnet.Client` and turns every failure into a `Wotex.BACnet.Error`.

  This includes exceptions, exits and answers of the wrong form. An optional function that is missing gives
  `:not_supported`. There is no time limit here; the client must keep to the time that it gets.
  """

  alias Wotex.BACnet.Error

  @doc false
  @spec optional(module(), atom(), [term()]) :: {:ok, term()} | :ok | {:error, Error.t()}
  def optional(module, function, arguments) do
    with {:module, ^module} <- Code.ensure_loaded(module),
         true <- function_exported?(module, function, length(arguments)) do
      invoke(module, function, arguments)
    else
      _ -> {:error, Error.new(:not_supported)}
    end
  end

  @doc false
  @spec invoke(module(), atom(), [term()]) :: {:ok, term()} | :ok | {:error, Error.t()}
  def invoke(module, function, args) do
    case apply(module, function, args) do
      {:ok, _} = result -> result
      :ok when function in [:disconnect, :unsubscribe] -> :ok
      {:error, %Error{} = error} -> {:error, Error.normalize(error)}
      {:error, _} -> {:error, Error.new(:transport_error)}
      _ -> {:error, Error.new(:invalid_transport_return)}
    end
  rescue
    _ -> {:error, Error.new(:transport_exception)}
  catch
    :exit, _ -> {:error, Error.new(:transport_exit)}
    :throw, _ -> {:error, Error.new(:transport_throw)}
  end
end
