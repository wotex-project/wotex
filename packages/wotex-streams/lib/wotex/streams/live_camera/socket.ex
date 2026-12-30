defmodule Wotex.Streams.LiveCamera.Socket do
  @moduledoc false

  alias Wotex.Streams.{LiveCamera, Schema}
  alias Wotex.Streams.LiveCamera.Wire
  alias Wotex.Streams.SecureCamera.{Route, TLS}
  alias Wotex.Streams.SecureCamera.Wire, as: SecureWire

  @options [
    :binary,
    active: false,
    packet: :raw,
    buffer: 8192,
    send_timeout: 500,
    send_timeout_close: true
  ]

  @doc false
  @spec connect(map(), map(), non_neg_integer()) :: {:ok, term()} | {:error, map()}
  def connect(%{route: %Route{}} = s, action, _) do
    TLS.connect(s.route, @options, action.deadline, [s.session, s.options.owner, action.caller])
  end

  def connect(s, _, remaining) do
    with {:ok, port} <- LiveCamera.endpoint(s.route),
         {:ok, socket} <- :gen_tcp.connect({127, 0, 0, 1}, port, @options, remaining) do
      {:ok, socket}
    else
      _ -> Schema.error("source_lost")
    end
  end

  @doc false
  @spec request(map(), 1..4, integer()) :: {:ok, iodata()} | {:error, map()}
  def request(%{route: %Route{}} = s, seq, cutoff) do
    with {:ok, credential} <- TLS.credentials(s.route, cutoff) do
      id = if s.camera, do: elem(s.camera, 0)
      {:ok, SecureWire.request(seq, s.route, id, credential)}
    end
  end

  def request(s, seq, _), do: {:ok, Wire.request(seq, s.route, s.camera)}

  @doc false
  @spec response(map(), 1..4, binary()) :: :more | {:ok, term(), binary()} | {:error, map()}
  def response(%{route: %Route{}} = s, seq, data),
    do: SecureWire.response(data, seq, s.route, s.camera)

  def response(s, seq, data), do: Wire.response(data, seq, s.route, s.camera)

  @doc false
  @spec activate(map(), false | :once) :: :ok | {:error, term()}
  def activate(%{route: %Route{}} = s, active), do: :ssl.setopts(s.socket, active: active)
  def activate(s, active), do: :inet.setopts(s.socket, active: active)

  @doc false
  @spec write(map(), iodata()) :: :ok | {:error, term()}
  def write(%{route: %Route{}} = s, bytes), do: :ssl.send(s.socket, bytes)
  def write(s, bytes), do: :gen_tcp.send(s.socket, bytes)

  @doc false
  @spec read(map(), non_neg_integer()) :: {:ok, binary()} | {:error, term()}
  def read(%{route: %Route{}} = s, ms), do: :ssl.recv(s.socket, 0, ms)
  def read(s, ms), do: :gen_tcp.recv(s.socket, 0, ms)

  @doc false
  @spec close(map()) :: :ok
  def close(%{socket: nil}), do: :ok
  def close(%{route: %Route{}, socket: socket}), do: TLS.close(socket)
  def close(%{socket: socket}), do: :gen_tcp.close(socket)
  def close(_), do: :ok

  @doc false
  @spec pending(map(), 1..4) :: {:ok, binary(), non_neg_integer()} | {:error, map()}
  def pending(%{route: %Route{}} = s, 4) do
    with {:ok, data} <- queued(s),
         {:ok, partial, count} <- SecureWire.quiesce(data, s.count) do
      # Check bytes already available in passive mode before this request.
      case read(s, 0) do
        {:error, :timeout} ->
          {:ok, partial, count}

        {:ok, bytes} when byte_size(partial) + byte_size(bytes) <= s.buffer_limit ->
          SecureWire.quiesce(partial <> bytes, count)

        {:ok, _} ->
          Schema.error("protocol_error")

        _ ->
          Schema.error("source_lost")
      end
    end
  end

  def pending(s, _), do: {:ok, "", s.count}

  defp queued(%{socket: socket, buffer: data} = s) do
    # A single active-once message may already be queued when stop wins.
    receive do
      {:ssl, ^socket, chunk}
      when is_binary(chunk) and byte_size(data) + byte_size(chunk) <= s.buffer_limit ->
        {:ok, data <> chunk}

      {:ssl, ^socket, _} ->
        Schema.error("protocol_error")
    after
      0 -> {:ok, data}
    end
  end
end
