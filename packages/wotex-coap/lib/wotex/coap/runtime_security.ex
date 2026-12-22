defmodule Wotex.CoAP.RuntimeSecurity do
  @moduledoc """
  Chooses the credentials for a request of `Wotex.Runtime`.

  | Connection | Credentials |
  | --- | --- |
  | Plain UDP | None; giving them is an error |
  | DTLS or OSCORE | A `Wotex.CoAP.Security`, with the request or in the settings. Both is an error |

  For observing, they must be in the settings. It never uses a less secure connection instead.
  """

  alias Wotex.CoAP.{Error, Security}

  @doc false
  @spec options(:coap | :coaps, term(), keyword()) :: {:ok, keyword()} | {:error, Error.t()}
  def options(:coap, immediate, config) do
    case {immediate, Keyword.fetch(config, :security)} do
      {nil, :error} -> {:ok, [scheme: :coap]}
      {nil, {:ok, %Security{mode: :oscore} = security}} -> authenticated(:coap, security)
      {%Security{mode: :oscore} = security, :error} -> authenticated(:coap, security)
      _ -> failure()
    end
  end

  def options(:coaps, immediate, config) do
    case {immediate, Keyword.fetch(config, :security)} do
      {nil, {:ok, %Security{mode: mode} = security}} when mode in [:dtls_psk, :dtls_pki] ->
        authenticated(:coaps, security)

      {%Security{mode: mode} = security, :error} when mode in [:dtls_psk, :dtls_pki] ->
        authenticated(:coaps, security)

      _ ->
        failure()
    end
  end

  def options(_, _, _), do: failure()

  defp authenticated(scheme, security) do
    with :ok <- Security.validate(security),
         do: {:ok, [scheme: scheme, security: security]}
  end

  defp failure, do: {:error, Error.new(:invalid_security)}
end
