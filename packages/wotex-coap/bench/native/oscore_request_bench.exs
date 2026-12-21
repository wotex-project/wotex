Code.require_file("support/libcoap_peer.exs", __DIR__)

alias Wotex.CoAP
alias Wotex.CoAP.Bench.LibcoapPeer
alias Wotex.CoAP.Message

# Protected unary requests through the public API: one native OSCORE session
# (the Mix-built helper under custody) against the pinned libcoap peer. The
# small resources are seeded over plain UDP. Use the same protected session
# for the larger resource and verify every Block2 body, including echoed PUTs.
workspace = System.fetch_env!("WOTEX_COAP_BENCH_WORKSPACE")
scratch = System.fetch_env!("WOTEX_COAP_BENCH_SCRATCH")
peer = LibcoapPeer.start!(workspace, scratch, [<<1>>])

pattern = fn size ->
  binary_part(
    :binary.copy(:erlang.list_to_binary(Enum.to_list(0..255)), div(size, 256) + 1),
    0,
    size
  )
end

small = pattern.(64)
medium = pattern.(512)
large = pattern.(16_384)
body = :binary.copy(<<0x5A>>, 512)

try do
  {:ok, writer} = CoAP.connect(LibcoapPeer.plain_options(peer))
  {:ok, %Message{code: 65}} = CoAP.put(writer, "/bench/small", small, content_format: :octet_stream)

  {:ok, %Message{code: 65}} =
    CoAP.put(writer, "/bench/medium", medium, content_format: :octet_stream)

  {:ok, %Message{code: 65}} =
    CoAP.put(writer, "/bench/written", body, content_format: :octet_stream)

  :ok = CoAP.disconnect(writer)

  {:ok, session} = CoAP.connect(LibcoapPeer.session_options(peer, <<1>>))

  try do
    {:ok, %Message{code: 65, payload: ^large}} =
      CoAP.put(session, "/bench/block", large, content_format: :octet_stream)

    Benchee.run(
      %{
        "GET, 64-byte representation" => fn ->
          {:ok, %Message{code: 69, payload: ^small}} = CoAP.get(session, "/bench/small")
        end,
        "GET, 512-byte representation" => fn ->
          {:ok, %Message{code: 69, payload: ^medium}} = CoAP.get(session, "/bench/medium")
        end,
        "GET, 16 KiB representation" => fn ->
          {:ok, %Message{code: 69, payload: ^large}} = CoAP.get(session, "/bench/block")
        end,
        "PUT, 16 KiB body" => fn ->
          {:ok, %Message{code: 68, payload: ^large}} =
            CoAP.put(session, "/bench/block", large, content_format: :octet_stream)
        end,
        "PUT, 512-byte body" => fn ->
          {:ok, %Message{code: 68}} =
            CoAP.put(session, "/bench/written", body, content_format: :octet_stream)
        end
      },
      warmup: 1,
      time: 5,
      formatters: [
        Benchee.Formatters.Console,
        {Benchee.Formatters.Markdown,
         file: System.fetch_env!("WOTEX_BENCH_OUTPUT"),
         title: "# " <> System.fetch_env!("WOTEX_BENCH_TITLE"),
         description: System.fetch_env!("WOTEX_BENCH_DESCRIPTION")}
      ]
    )
  after
    :ok = CoAP.disconnect(session)
  end
after
  LibcoapPeer.stop(peer)
end
