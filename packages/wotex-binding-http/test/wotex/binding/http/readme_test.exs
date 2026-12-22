defmodule Wotex.Binding.HTTP.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Binding.HTTP.Test.Factory
  alias Wotex.Binding.HTTP.Transport

  @readme Path.expand("../../../../README.md", __DIR__)

  setup_all do
    # The README asks for these in `extra_applications`; this package has neither.
    Enum.each([:inets, :ssl], &Mix.ensure_application!/1)
    {:ok, _} = Application.ensure_all_started([:inets, :ssl])
    %{transports: transports()}
  end

  test "the README client reads, writes and reports failures over a real connection", context do
    %{http: {Transport, config}} = context.transports
    execution = Factory.context({:bearer, "secret"})
    href = serve(["200 OK", "204 No Content", "503 Service Unavailable"])

    read = Factory.request(:readproperty, nil, %{"href" => href})
    assert {:ok, %{status: :ok, payload: 21.5}} = Transport.request(read, execution, config)
    assert_receive {:request, "GET /value HTTP/1.1\r\n" <> fields}
    assert fields =~ "authorization: Bearer secret"
    assert fields =~ "user-agent: my-app"

    write = Factory.request(:writeproperty, 22, %{"href" => href})
    assert {:ok, _} = Transport.request(write, execution, config)
    assert_receive {:request, "PUT /value HTTP/1.1\r\n" <> fields}
    assert fields =~ "content-type: application/json"
    assert String.ends_with?(fields, "\r\n\r\n22")

    assert {:error, %{class: :unavailable}} = Transport.request(read, execution, config)
    assert_receive {:request, "GET " <> _}

    # Nothing listens any more.
    assert {:error, %{class: :unavailable} = error} = Transport.request(read, execution, config)
    refute inspect(error) =~ "secret"

    observe = Factory.request(:observeproperty, nil, %{"href" => href, "subprotocol" => "sse"})
    assert {:error, _} = Transport.subscribe(observe, self(), execution, config)
  end

  # Answers one connection for each status and then stops listening.
  defp serve(statuses) do
    test = self()
    {:ok, listener} = :gen_tcp.listen(0, [:binary, active: false, ip: {127, 0, 0, 1}])
    {:ok, port} = :inet.port(listener)

    start_supervised!(
      {Task,
       fn ->
         for status <- statuses do
           {:ok, socket} = :gen_tcp.accept(listener)
           send(test, {:request, receive_request(socket, "")})
           :ok = :gen_tcp.send(socket, response(status))
           :gen_tcp.close(socket)
         end

         :gen_tcp.close(listener)
         send(test, :closed)
       end}
    )

    :ok = :gen_tcp.controlling_process(listener, self())
    "http://127.0.0.1:#{port}/value"
  end

  defp receive_request(socket, received) do
    {:ok, data} = :gen_tcp.recv(socket, 0, 2_000)
    received = received <> data

    with [head, body] <- String.split(received, "\r\n\r\n", parts: 2),
         length = Regex.run(~r/content-length: (\d+)/i, head, capture: :all_but_first) || ["0"],
         true <- byte_size(body) >= String.to_integer(hd(length)) do
      received
    else
      _ -> receive_request(socket, received)
    end
  end

  defp response("200" <> _ = status),
    do: head(status) <> "content-type: application/json\r\ncontent-length: 4\r\n\r\n21.5"

  defp response("204" <> _ = status), do: head(status) <> "\r\n"
  defp response(status), do: head(status) <> "content-length: 0\r\n\r\n"

  defp head(status), do: "HTTP/1.1 #{status}\r\nconnection: close\r\n"

  defp transports do
    [client, setup] =
      ~r/```elixir\n(.*?)```/s
      |> Regex.scan(File.read!(@readme), capture: :all_but_first)
      |> List.flatten()
      |> Enum.reject(&(&1 =~ "def deps"))
      |> Enum.map(&String.replace(&1, "MyApp", inspect(__MODULE__)))

    Code.eval_string(client)
    {_, binding} = Code.eval_string(setup)
    assert [%{id: :http}] = binding[:profiles]
    binding[:transports]
  end
end
