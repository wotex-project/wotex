defmodule CameraPeer do
  @moduledoc false

  @vector JSON.decode!(
            File.read!(Application.app_dir(:wotex_streams, "priv/vectors/live-camera.json"))
          )

  @spec listen(pid(), keyword()) :: {map(), pid()}
  def listen(owner, opts \\ []) do
    {:ok, listening} =
      :gen_tcp.listen(0, [:binary, ip: {127, 0, 0, 1}, active: false, packet: :line])

    {:ok, port} = :inet.port(listening)
    replace = &String.replace(&1, ":8554/", ":#{port}/")
    route = Map.take(@vector, ~w(uri track ssrc cname)) |> Map.update!("uri", replace)
    responses = Enum.map(@vector["responses"], replace)

    pid =
      spawn_link(fn ->
        with {:ok, socket} <- :gen_tcp.accept(listening, 5000) do
          send(owner, {:connected, self(), socket})
          serve(socket, owner, responses, 1, opts)
        end
      end)

    {route, pid}
  end

  defp serve(socket, owner, [response | rest], seq, opts) do
    case read(socket, "") do
      {:ok, request} ->
        send(owner, {:request, self(), seq, request})

        if opts[:drop] == seq do
          :gen_tcp.close(socket)
        else
          body = if seq == 3, do: opts[:frames] || "", else: ""
          data = if opts[:replace] == seq, do: "RTSP/1.0 400 Bad\r\n\r\n", else: response
          :ok = :gen_tcp.send(socket, [data, body])
          serve(socket, owner, rest, seq + 1, opts)
        end

      _ ->
        send(owner, {:closed, self()})
    end
  end

  defp serve(socket, owner, [], _, _) do
    {:error, :closed} = :gen_tcp.recv(socket, 0, 3000)
    send(owner, {:closed, self()})
  end

  defp read(socket, data) when byte_size(data) < 2048 do
    case :gen_tcp.recv(socket, 0, 5000) do
      {:ok, "\r\n"} -> {:ok, data <> "\r\n"}
      {:ok, line} -> read(socket, data <> line)
      error -> error
    end
  end
end
