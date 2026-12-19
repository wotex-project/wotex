defmodule InstalledUpdatesTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Runtime.Implementation.{Admission, Error, Policy}

  @moduletag :tmp_dir

  setup %{tmp_dir: directory} do
    host = InstalledRuntime.install(InstalledRuntime.deployment())
    path = Path.join(directory, "consumer.version")
    File.write!(path, <<11::64, 0::256>>, [:exclusive, :sync])

    pairs = Map.new(["signer.a", "signer.b"], &{&1, :crypto.generate_key(:eddsa, :ed25519)})
    keys = Map.new(pairs, fn {name, {public, _}} -> {name, public} end)
    authority = %{keys: keys, now: 100, revoked: [], revision: "review.1", path: path}

    publish = fn payload ->
      bytes = :erlang.term_to_binary(payload, [:deterministic])

      signatures =
        Map.new(pairs, fn {name, {_, key}} ->
          {name, :crypto.sign(:eddsa, :none, bytes, [key, :ed25519])}
        end)

      {payload, signatures}
    end

    identity = %{
      descriptor: host.descriptor.sha256,
      deployment: host.inputs.trust.value["deployment"],
      target: host.inputs.target,
      scope: host.inputs.scope
    }

    payload = %{profile: :consumer_v1, root: 7, targets: 12, expires: 200, identity: identity}
    {:ok, host: host, authority: authority, publish: publish, payload: payload}
  end

  test "only an independently verified and admitted update advances the version file", %{
    host: host,
    authority: authority,
    publish: publish,
    payload: payload
  } do
    {_, signatures} = candidate = publish.(payload)
    previous = File.read!(authority.path)
    a = signatures["signer.a"]
    key = authority.keys["signer.a"]

    for {error, decision, release} <- [
          {:trust_unavailable, %{authority | now: nil}, candidate},
          {:trust_unavailable, %{authority | keys: nil}, candidate},
          {:trust_unavailable, put_in(authority, [:keys, "signer.b"], key),
           {payload, Map.put(signatures, "signer.b", a)}},
          {:trust_unavailable, authority, publish.(%{payload | root: 8})},
          {:trust_unavailable, authority, {payload, Map.take(signatures, ["signer.a"])}},
          {:trust_unavailable, authority, {payload, Map.put(signatures, "signer.b", a)}},
          {:trust_unavailable, authority, {%{payload | targets: 13}, signatures}},
          {:trust_expired, %{authority | now: 200}, candidate},
          {:trust_revoked, %{authority | revoked: ["signer.b"]}, candidate},
          {:rollback_denied, authority, publish.(%{payload | targets: 10})},
          {:rollback_denied, authority, publish.(%{payload | targets: 11})}
        ] do
      assert {:error, ^error} = InstalledVerifier.check(:install, host, decision, release)
      assert File.read!(authority.path) == previous
    end

    for {field, value} <- [
          descriptor: String.duplicate("0", 64),
          deployment: Map.put(payload.identity.deployment, "identity", String.duplicate("1", 64)),
          target: "other.target",
          scope: "other.scope"
        ] do
      other = publish.(put_in(payload, [:identity, field], value))

      assert {:error, :identity_mismatch} =
               InstalledVerifier.check(:install, host, authority, other)

      assert File.read!(authority.path) == previous
    end
  end

  test "a policy refusal or failed version write returns no decision", %{
    host: host,
    authority: authority,
    publish: publish,
    payload: payload
  } do
    candidate = publish.(payload)
    previous = File.read!(authority.path)
    {:ok, denied} = Policy.new(Map.put(host.inputs.policy.value, "security_status", "denied"))
    refused = put_in(host.inputs.policy, denied)

    assert {:error, :security_denied} =
             InstalledVerifier.check(:install, refused, authority, candidate)

    assert File.read!(authority.path) == previous

    File.mkdir!(authority.path <> ".next")

    assert {:error, :trust_unavailable} =
             InstalledVerifier.check(:install, host, authority, candidate)

    assert File.read!(authority.path) == previous
    File.rmdir!(authority.path <> ".next")

    File.rm!(authority.path)

    assert {:error, :trust_unavailable} =
             InstalledVerifier.check(:install, host, authority, candidate)

    File.write!(authority.path, <<12>>)

    assert {:error, :trust_unavailable} =
             InstalledVerifier.check(:install, host, authority, candidate)

    assert File.read!(authority.path) == <<12>>
  end

  test "a fresh reader can use only the exact current release and never falls back to a pin", %{
    host: host,
    authority: authority,
    publish: publish,
    payload: payload
  } do
    candidate = publish.(payload)
    {:ok, accepted} = install_and_exit(host, authority, candidate)
    assert accepted.trust.value["mode"] == "verified_update"
    assert <<12::64, digest::binary-size(32)>> = File.read!(authority.path)
    update = accepted.trust.value["update"]
    {^payload, signatures} = candidate

    assert digest ==
             :crypto.hash(
               :sha256,
               :erlang.term_to_binary({authority.keys, payload, signatures}, [:deterministic])
             )

    assert Base.encode16(digest, case: :lower) == update["signature_receipt_sha256"]
    assert update["high_water_versions"] == %{"root" => 7, "targets" => 12}
    assert {:ok, ^accepted} = InstalledVerifier.check(:current, host, authority, candidate)

    assert {:error, :rollback_denied} =
             InstalledVerifier.check(:install, host, authority, candidate)

    other = publish.(%{payload | expires: 201})
    assert {:error, :rollback_denied} = InstalledVerifier.check(:current, host, authority, other)

    old = InstalledRuntime.plan(%{host | inputs: accepted}, 1)

    assert {:error, %Error{code: :stale_admission}} =
             Admission.revalidate(old.admission, host.inputs)

    newer = publish.(%{payload | targets: 13})
    {:ok, current} = install_and_exit(host, authority, newer)

    assert {:error, :rollback_denied} =
             InstalledVerifier.check(:current, host, authority, candidate)

    assert {:error, :rollback_denied} =
             InstalledVerifier.check(:install, host, authority, candidate)

    assert {:error, :trust_revoked} =
             InstalledVerifier.check(:current, host, %{authority | revoked: ["signer.a"]}, newer)

    fresh = InstalledRuntime.plan(%{host | inputs: current}, 2)
    supervisor = start_supervised!({Task.Supervisor, max_children: 1})
    trace = :trace.session_create(__MODULE__, self(), [])

    read = fn ->
      {:ok, inputs} = InstalledVerifier.check(:current, host, %{authority | now: 199}, newer)
      inputs
    end

    try do
      1 = :trace.process(trace, supervisor, true, [:procs])

      assert {:error, %Error{code: :stale_admission}} =
               InstalledRuntime.decode(host, old, supervisor, "old", "1.2300", read)

      barrier(trace, supervisor)
      refute_received {:trace, ^supervisor, :spawn, _, _}

      assert {:ok, result} = InstalledRuntime.decode(host, fresh, supervisor, "new", "1.2300", read)
      assert result.instance_key == fresh.instance_key
      assert result.value == %{"type" => "decimal", "coefficient" => "123", "exponent" => -2}
      barrier(trace, supervisor)
      assert_received {:trace, ^supervisor, :spawn, _, _}
      refute_received {:trace, ^supervisor, :spawn, _, _}
      assert Task.Supervisor.children(supervisor) == []
      assert <<13::64, _::256>> = File.read!(authority.path)
    after
      :trace.session_destroy(trace)
    end
  end

  defp install_and_exit(host, authority, release) do
    reader = self()

    {writer, monitor} =
      spawn_monitor(fn ->
        send(reader, {self(), InstalledVerifier.check(:install, host, authority, release)})
      end)

    assert_receive {^writer, result}, 1_000
    assert_receive {:DOWN, ^monitor, :process, ^writer, :normal}, 1_000
    result
  end

  defp barrier(trace, supervisor) do
    ack = :trace.delivered(trace, supervisor)
    assert_receive {:trace_delivered, ^supervisor, ^ack}, 1_000
  end
end
