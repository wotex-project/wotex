Code.require_file("../test/support/secure_camera.exs", __DIR__)
Code.require_file("../test/support/secure_camera_client.exs", __DIR__)

alias Wotex.Streams.SecureCamera
alias Wotex.Streams.SecureCamera.{Media, Route, Wire}
alias Wotex.Streams.SecureCameraClient, as: Client
alias Wotex.Streams.SecureCameraPeer, as: Peer

identity = Peer.identity()
uri = "rtsps://127.0.0.1:8322/synthetic"

input = %{
  "uri" => uri,
  "track" => "trackID=0",
  "offer" => "tls-interleaved",
  "ca_der" => identity.ca,
  "certificate_sha256" => Base.encode16(:crypto.hash(:sha256, identity.cert), case: :lower),
  "credentials" => fn -> raise "admission must not request credentials" end
}

pin = SecureCamera.registration()
descriptor = Client.descriptor()
limits = Client.limits()
{:ok, route} = Route.new(input)
[describe, setup, play, teardown] = Enum.map(1..4, &Peer.response(&1, uri, offer: input["offer"]))
changed = String.replace(describe, "trackID=0", "trackID=1")
vector = JSON.decode!(File.read!("priv/vectors/secure-camera.json"))
payloads = Enum.map(vector["payloads"], &Base.decode16!/1)
aggregate = <<0x78>> <> :binary.copy(<<43::16, 0x61, 0::336>>, 32)
truncated = binary_part(aggregate, 0, byte_size(aggregate) - 1)

Benchee.run(
  %{
    "admit a pinned route" => fn ->
      {:ok, _} = SecureCamera.install(pin, descriptor, limits, input)
    end,
    "validate four replies" => fn ->
      {:ok, nil, ""} = Wire.response(describe, 1, route, nil)
      {:ok, {id, timeout, _}, ""} = Wire.response(setup, 2, route, nil)
      {:ok, nil, ""} = Wire.response(play, 3, route, {id, timeout})
      {:ok, nil, ""} = Wire.response(teardown, 4, route, {id, timeout})
    end,
    "refuse a changed control" => fn ->
      {:error, %{"code" => "protocol_error"}} = Wire.response(changed, 1, route, nil)
    end,
    "check four H.264 payloads" => fn -> true = Enum.all?(payloads, &Media.payload?/1) end,
    "check a 32-unit aggregate" => fn -> true = Media.payload?(aggregate) end,
    "refuse a short aggregate" => fn -> false = Media.payload?(truncated) end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  reduction_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/secure_camera.md",
     title: "# Protected camera validation",
     description:
       "CPU checks with prebuilt synthetic bytes. Admission includes descriptor and DER checks. No sockets, handshakes, credential retrieval or video decoding."}
  ]
)
