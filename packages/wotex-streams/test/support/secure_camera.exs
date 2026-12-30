defmodule Wotex.Streams.SecureCameraPeer do
  @moduledoc false

  @ip {127, 0, 0, 1}
  @ssrc "1234ABCD"
  @session "trial-7;timeout=55"
  @transport "RTP/AVP/TCP;unicast;interleaved=0-1"

  @doc "Creates a throwaway test chain. Only the test peer holds the leaf key."
  @spec identity(binary()) :: map()
  def identity(address \\ <<127, 0, 0, 1>>) do
    opts = [digest: :sha256, key: {:namedCurve, :secp256r1}]
    ca = :public_key.pkix_test_root_cert(~c"Camera fixture authority", opts)
    san = {:Extension, {2, 5, 29, 17}, false, [iPAddress: address]}
    peer = Keyword.put(opts, :extensions, [san])
    data = :public_key.pkix_test_data(%{root: ca, intermediates: [], peer: peer})
    %{cert: data[:cert], key: data[:key], ca: ca.cert}
  end

  @doc "Starts an isolated one-connection server and returns the consumer's route."
  @spec listen(keyword()) :: {map(), pid()}
  def listen(opts \\ []) do
    {:ok, _} = Application.ensure_all_started(:ssl)
    owner = self()
    chain = identity(Keyword.get(opts, :ip, <<127, 0, 0, 1>>))
    secret = Base.encode16(:crypto.strong_rand_bytes(16))
    auth = Base.encode64("observer:" <> secret)
    {:ok, pid} = Task.start_link(fn -> server(chain, owner, auth, opts) end)
    ExUnit.Callbacks.on_exit(fn -> if Process.alive?(pid), do: Process.exit(pid, :kill) end)

    receive do
      {:listening, ^pid, uri} ->
        credentials = fn ->
          send(owner, {:resolve, pid})
          {:ok, "observer", secret}
        end

        {%{
           "uri" => uri,
           "track" => "trackID=0",
           "offer" => Keyword.get(opts, :offer, "avp"),
           "ca_der" => chain.ca,
           "certificate_sha256" => Base.encode16(:crypto.hash(:sha256, chain.cert), case: :lower),
           "credentials" => credentials
         }, pid}
    after
      3000 -> raise "listener did not start"
    end
  end

  defp server(chain, owner, auth, opts) do
    {:ok, listener} =
      :ssl.listen(0, [
        :binary,
        active: false,
        ip: @ip,
        versions: [:"tlsv1.3"],
        key: chain.key,
        cert: chain.cert,
        log_level: :none
      ])

    {:ok, {@ip, port}} = :ssl.sockname(listener)
    uri = "rtsps://127.0.0.1:#{port}/test/camera"
    send(owner, {:listening, self(), uri})

    try do
      with {:ok, socket} <- :ssl.transport_accept(listener, 8000) do
        send(owner, {:connected, self()})
        if opts[:hold_handshake], do: Process.sleep(4000)

        with {:ok, tls} <- :ssl.handshake(socket, 3000) do
          try do
            peer = %{socket: tls, uri: uri, owner: owner, opts: opts, auth: auth}
            serve(peer, 1)
          after
            :ssl.close(tls, 0)
          end
        end
      end
    after
      :ssl.close(listener)
      send(owner, {:closed, self()})
    end
  end

  defp serve(peer, seq) do
    with {:ok, request} <- read(peer.socket, ""),
         true <- seq in 1..4 and request == expected(peer, seq) do
      send(peer.owner, {:request, self(), seq})

      cond do
        peer.opts[:drop] == seq ->
          :dropped

        peer.opts[:challenge] == seq ->
          :ssl.send(peer.socket, "RTSP/1.0 401 Unauthorized\r\nCSeq: #{seq}\r\n\r\n")

        peer.opts[:hold_reply] == seq ->
          receive do
            :finish -> :ok
          after
            3000 -> :timeout
          end

        true ->
          respond(peer, seq)
      end
    else
      false -> send(peer.owner, {:unexpected, self()})
      _ -> :done
    end
  end

  defp read(socket, data) when byte_size(data) < 4096 do
    if String.ends_with?(data, "\r\n\r\n") do
      {:ok, data}
    else
      with {:ok, chunk} <- :ssl.recv(socket, 0, 6000), do: read(socket, data <> chunk)
    end
  end

  defp read(_, _), do: :error

  defp expected(%{uri: uri, auth: auth}, seq) do
    {line, field} =
      case seq do
        1 -> {"DESCRIBE " <> uri, "Accept: application/sdp"}
        2 -> {"SETUP " <> uri <> "/trackID=0", "Transport: " <> @transport}
        3 -> {"PLAY " <> uri <> "/", "Session: trial-7"}
        4 -> {"TEARDOWN " <> uri <> "/", "Session: trial-7"}
      end

    "#{line} RTSP/1.0\r\nCSeq: #{seq}\r\nAuthorization: Basic #{auth}\r\n#{field}\r\n\r\n"
  end

  defp respond(peer, seq) do
    reply = response(seq, peer.uri, peer.opts)
    media = if seq == 3, do: peer.opts[:media] || [], else: []
    prefix = if seq == 4, do: peer.opts[:tail] || [], else: []

    with :ok <- :ssl.send(peer.socket, [prefix, reply, media]),
         false <- seq == 3 and peer.opts[:truncate] == true,
         true <- seq < 4 do
      if seq == 3 and peer.opts[:later] != nil do
        receive do
          :continue -> :ssl.send(peer.socket, peer.opts[:later])
        after
          3000 -> :timeout
        end
      end

      serve(peer, seq + 1)
    end
  end

  @doc "Returns literal protocol messages independently of the client parser."
  @spec response(1..4, binary(), keyword()) :: binary()
  def response(seq, uri, opts \\ []) do
    fields =
      case seq do
        1 -> description(uri, opts)
        2 -> "Session: #{@session}\r\nTransport: #{@transport};ssrc=#{@ssrc}\r\n\r\n"
        3 -> "Session: #{@session}\r\nRTP-Info: url=#{uri}/trackID=0#{opts[:baseline]}\r\n\r\n"
        4 -> "\r\n"
      end

    n = if opts[:wrong_seq] == seq, do: seq + 1, else: seq
    "RTSP/1.0 200 OK\r\nCSeq: #{n}\r\nServer: test\r\n" <> fields
  end

  defp description(uri, opts) do
    offer =
      case opts[:offer] do
        "tls-interleaved" -> "m=video 0 RTP/SAVP 96\r\na=key-mgmt:mikey AQIDBA=="
        _ -> "m=video 0 RTP/AVP 96"
      end

    body =
      Enum.join(
        [
          "v=0",
          "o=- 0 0 IN IP4 127.0.0.1",
          "s=Fixture",
          "c=IN IP4 0.0.0.0",
          "t=0 0",
          offer,
          "a=control:trackID=0",
          "a=rtpmap:96 H264/90000",
          "a=fmtp:96 packetization-mode=1",
          ""
        ],
        "\r\n"
      )

    "Content-Base: #{uri}/\r\nContent-Length: #{byte_size(body)}\r\nContent-Type: application/sdp\r\n\r\n" <>
      body
  end

  @doc "Frames the sender's own packets for TLS interleaving."
  @spec frame(binary(), 0 | 1) :: binary()
  def frame(data, channel \\ 0), do: <<36, channel, byte_size(data)::16, data::binary>>
end
