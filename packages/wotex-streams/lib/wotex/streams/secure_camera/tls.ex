defmodule Wotex.Streams.SecureCamera.TLS do
  @moduledoc false

  alias Wotex.Streams.{Schema, Worker}
  alias Wotex.Streams.SecureCamera.Route

  @doc "Transfers one verified TLS connection to the producer within the authorized lifetime."
  @spec connect(Route.t(), list(), integer(), [pid()]) :: {:ok, term()} | {:error, map()}
  def connect(route, options, deadline, roles) do
    owner = self()
    ticket = make_ref()
    monitors = Map.new(roles, &{Process.monitor(&1), &1})

    try do
      result =
        Worker.run(deadline, monitors, fn ->
          handshake(route, options, deadline, owner, ticket)
        end)

      received(result, ticket)
    after
      for {ref, _} <- monitors, do: Process.demonitor(ref, [:flush])
    end
  end

  defp handshake(route, options, deadline, owner, ticket) do
    opts = [
      versions: [:"tlsv1.3"],
      verify: :verify_peer,
      cacerts: [route.input["ca_der"]],
      server_name_indication: :disable,
      log_level: :none
    ]

    timeout = max(0, div(deadline - Worker.now(), 1000))

    with {:ok, socket} <- :ssl.connect(route.address, route.port, options ++ opts, timeout),
         {:ok, der} <- :ssl.peercert(socket),
         true <- :crypto.hash(:sha256, der) == route.leaf,
         true <- :public_key.pkix_verify_hostname(der, ip: route.address) do
      # Signal before transferring ownership. Cancellation between transfer
      # and worker exit must still leave a socket the parent can release.
      send(owner, {ticket, socket})
      :ssl.controlling_process(socket, owner)
    else
      _ -> :refused
    end
  end

  defp received(result, ticket) do
    receive do
      {^ticket, socket} ->
        if result == {:done, :ok} do
          {:ok, socket}
        else
          close(socket)
          Schema.error("source_lost")
        end
    after
      0 -> Schema.error("source_lost")
    end
  end

  @doc false
  @spec close(:ssl.sslsocket()) :: :ok
  def close(socket) do
    # Retire locally even if the transfer was cancelled or the server withheld its reply.
    :ssl.shutdown(socket, :read_write)
    :ssl.close(socket, 0)
    :ok
  end

  @doc "Resolves one Basic credential only after peer verification."
  @spec credentials(Route.t(), integer()) :: {:ok, binary()} | {:error, map()}
  def credentials(route, cutoff) do
    with {:done, {:ok, user, password}} <- Worker.run(cutoff, %{}, route.input["credentials"]),
         true <- is_binary(user) and byte_size(user) in 1..64,
         true <- is_binary(password) and byte_size(password) in 1..128,
         true <- Regex.match?(~r/\A[!-9;-~]+\z/, user),
         true <- Regex.match?(~r/\A[ -~]+\z/, password) do
      {:ok, Base.encode64(user <> ":" <> password)}
    else
      _ -> Schema.error("unauthorized")
    end
  end
end
