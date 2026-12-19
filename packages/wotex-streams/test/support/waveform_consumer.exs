defmodule SampleConsumer.Sink do
  @moduledoc false

  @behaviour Wotex.Streams.Binding

  @impl Wotex.Streams.Binding
  def prepare(config, %{"direction" => "send"}, _), do: {:ok, config}

  @impl Wotex.Streams.Binding
  def open(config, _, _), do: {:ok, config}

  @impl Wotex.Streams.Binding
  def control({observer, mode}, original, context) do
    send(observer, {:transition, context.session, original["operation"], self()})
    if mode == :blocked, do: Process.sleep(:infinity)
    {:ok, result(context, "reported")}
  end

  @impl Wotex.Streams.Binding
  def send_frame({observer, _}, %{"payload" => <<value::signed-16>>}, context) do
    send(observer, {:sample, context.session, value})
    {:ok, 2}
  end

  def send_frame(_, _, _), do: {:error, %{"code" => "unsupported_format", "path" => []}}

  @impl Wotex.Streams.Binding
  def status(_, context), do: {:ok, context.status}

  @impl Wotex.Streams.Binding
  def close({observer, :held_release}, context) do
    send(observer, {:releasing, context.session, self(), context.local_only})

    receive do
      :freed ->
        send(observer, {:released, context.session})
        {:ok, result(context, "closed")}
    end
  end

  def close({observer, mode}, context) do
    send(observer, {:release, context.session, context.local_only})

    if mode == :blocked,
      do: {:error, %{"code" => "cleanup_unconfirmed", "path" => []}},
      else: {:ok, result(context, "closed")}
  end

  defp result(%{status: status, original: original}, disposition) do
    %{
      "session_id" => status["session_id"],
      "session_epoch" => status["session_epoch"],
      "request_id" => original["request_id"],
      "request_sequence" => original["request_sequence"],
      "disposition" => disposition,
      "status" => status,
      "error" => nil
    }
  end
end

defmodule SampleConsumerTest do
  @moduledoc false

  use ExUnit.Case

  alias Wotex.Streams.{Registration, Session}

  @vector File.read!(Application.app_dir(:wotex_streams, "priv/vectors/session.json"))
  @example JSON.decode!(@vector)
  @pins JSON.decode!(File.read!(Path.join(__DIR__, "inputs.json")))
  @actual %{
    "implementation" =>
      :crypto.hash(:sha256, File.read!(__ENV__.file)) |> Base.encode16(case: :lower),
    "vectors" => :crypto.hash(:sha256, @vector) |> Base.encode16(case: :lower)
  }
  @clock @example["frame"]["received_at"]["clock_epoch"]
  @format %{
    "id" => "urn:example:signed-sample",
    "version" => "1.0.0",
    "sha256" =>
      :crypto.hash(:sha256, "signed 16-bit big-endian sample") |> Base.encode16(case: :lower)
  }
  @profile %{
    "id" => "urn:example:local-sink",
    "version" => "1.0.0",
    "sha256" => :crypto.hash(:sha256, "sample to local process") |> Base.encode16(case: :lower)
  }

  defp registration(hashes) do
    # The local sink's contract and implementation live in this same consumer file.
    reference = fn kind, source ->
      %{
        "id" => "urn:example:sink:" <> kind,
        "version" => "1.0.0",
        "sha256" => Map.fetch!(hashes, source)
      }
    end

    %{
      "profile" => @profile,
      "directions" => ["send"],
      "operations" => ~w(close open start status),
      "roles" => ["urn:example:waveform"],
      "format_contracts" => [@format],
      "implementation_ref" => reference.("implementation", "implementation"),
      "parameter_schema" => reference.("parameters", "implementation"),
      "security_contract" => reference.("security", "implementation"),
      "resource_contract" => reference.("resources", "implementation"),
      "timing_contract" => reference.("timing", "implementation"),
      "lifecycle_contract" => reference.("lifecycle", "implementation"),
      "vector_ref" => reference.("vector", "vectors")
    }
  end

  defp options(owner, mode) do
    track = hd(@example["descriptor"]["tracks"])
    stream = hd(@example["status"]["streams"])

    descriptor = %{
      @example["descriptor"]
      | "direction" => "send",
        "profile" => @profile,
        "tracks" => [%{track | "format_ref" => @format, "maximum_frame_bytes" => 2}]
    }

    status = %{
      @example["status"]
      | "profile" => @profile,
        "streams" => [%{stream | "format_ref" => @format}]
    }

    actual = registration(@actual)
    limits = %{@example["limits"] | "guard_poll_ms" => 400}
    assert :ok = Registration.check(registration(@pins), actual, descriptor, "open", limits)

    %{
      owner: owner,
      receiver: self(),
      producer: self(),
      restart: :temporary,
      descriptor: descriptor,
      initial_status: status,
      limits: limits,
      binding: {SampleConsumer.Sink, {self(), mode}},
      profile: %{descriptor: descriptor, flags: [], operations: actual["operations"]},
      clock_epoch: @clock,
      clock: fn -> {@clock, 0} end,
      guard: fn _ -> {:ok, "one sink", 1_500_000} end,
      lease_ms: 1000,
      basis: "one sink",
      next_epochs: fn _ -> :unsupported end
    }
  end

  defp request(n, operation) do
    %{
      @example["control"]
      | "request_id" => operation,
        "request_sequence" => Integer.to_string(n),
        "operation" => operation
    }
  end

  test "the pinned sink refuses changed delivery and contract identities before opening" do
    %{descriptor: d, limits: limits} = options(self(), :normal)
    pin = registration(@pins)
    actual = registration(@actual)
    bytes = byte_size(JSON.encode!(pin))
    assert {:ok, ^pin} = Registration.new(pin, %{limits | "max_control_bytes" => bytes})

    assert {:error, %{"code" => "invalid_input"}} =
             Registration.new(pin, %{limits | "max_control_bytes" => bytes - 1})

    required = %{d | "requires" => [pin["lifecycle_contract"]]}
    assert :ok = Registration.check(pin, actual, required, "open", limits)
    missing = put_in(required, ["requires", Access.at(0), "version"], "1.0.1")

    assert {:error, %{"code" => "unsupported_profile"}} =
             Registration.check(pin, actual, missing, "open", limits)

    for key <- Map.keys(actual) do
      code = if key == "profile", do: "unsupported_profile", else: "stale_basis"

      assert {:error, %{"code" => ^code, "path" => []}} =
               Registration.check(pin, Map.delete(actual, key), d, "open", limits)
    end

    [first] = d["tracks"]
    later = %{first | "id" => String.duplicate("f", 32), "role" => "urn:example:extra"}
    unsupported = %{d | "tracks" => [first, later]}

    assert {:error, %{"code" => "unsupported_format"}} =
             Registration.check(pin, actual, unsupported, "start", limits)

    assert {:error, %{"code" => "unsupported_operation"}} =
             Registration.check(pin, actual, d, "pause", limits)

    assert {:error, %{"code" => "unsupported_profile"}} =
             Registration.check(pin, actual, %{d | "direction" => "receive"}, "open", limits)

    refute_received {:transition, _, _, _}
    refute_received {:sample, _, _}
  end

  test "a consumer-owned signed waveform port works without a media component" do
    pid = start_supervised!(Session.child_spec(options(self(), :normal)))
    assert {:ok, _} = Session.control(pid, request(1, "open"))
    assert {:ok, start} = Session.control(pid, request(2, "start"))
    assert {:ok, ^start} = Session.control(pid, request(2, "start"))
    assert_receive {:transition, ^pid, "start", _}
    refute_received {:transition, ^pid, _, _}

    frame = Map.put(@example["frame"], "payload", <<255, 254>>)
    assert {:error, _} = Session.ingest(pid, frame)
    assert :ok = Session.send_frame(pid, frame)
    assert_receive {:sample, ^pid, -2}
    assert {:error, %{"code" => "original_retired"}} = Session.send_frame(pid, frame)
    refute_received {:sample, _, _}

    assert {:ok, %{"status" => %{"streams" => [stream]}}} =
             Session.control(pid, request(3, "status"))

    assert stream["delivery"] == "local_acceptance"
    assert stream["accepted_bytes"] == "2"
    assert {:ok, _} = Session.control(pid, request(4, "close"))
    assert_receive {:release, ^pid, true}
  end

  test "loss of the owner during start reaps the worker even when local cleanup fails" do
    owner =
      spawn(fn ->
        receive do
          {:begin, pid} ->
            {:ok, _} = Session.control(pid, request(1, "open"))
            Session.control(pid, request(2, "start"))
        end
      end)

    on_exit(fn -> Process.exit(owner, :kill) end)
    pid = start_supervised!(Session.child_spec(options(owner, :blocked)))
    session = Process.monitor(pid)
    send(owner, {:begin, pid})
    assert_receive {:transition, ^pid, "start", worker}, 1000
    pending = Process.monitor(worker)
    Process.exit(owner, :kill)
    assert_receive {:DOWN, ^pending, :process, ^worker, :killed}, 1000
    assert_receive {:release, ^pid, true}, 1000
    assert_receive {:DOWN, ^session, :process, ^pid, :normal}, 1000
    refute_received {:transition, _, _, _}
    refute_received {:sample, _, _}
  end

  test "a second role loss cannot cancel the consumer's in-flight local release" do
    producer = spawn(fn -> Process.sleep(:infinity) end)
    receiver = spawn(fn -> Process.sleep(:infinity) end)

    on_exit(fn ->
      Process.exit(producer, :kill)
      Process.exit(receiver, :kill)
    end)

    selected = %{options(self(), :held_release) | producer: producer, receiver: receiver}
    pid = start_supervised!(Session.child_spec(selected))
    session = Process.monitor(pid)
    assert {:ok, _} = Session.control(pid, request(1, "open"))
    assert {:ok, _} = Session.control(pid, request(2, "start"))
    assert_receive {:transition, ^pid, "start", _}
    Process.exit(producer, :kill)
    assert_receive {:wotex_stream_lost, ^pid, %{"code" => "source_lost"}}, 1000
    assert_receive {:releasing, ^pid, worker, true}, 1000
    other = Process.monitor(receiver)
    Process.exit(receiver, :kill)
    assert_receive {:DOWN, ^other, :process, ^receiver, :killed}
    send(worker, :freed)
    assert_receive {:released, ^pid}
    assert_receive {:DOWN, ^session, :process, ^pid, :normal}, 1000
    refute_received {:wotex_stream_lost, ^pid, _}
    refute_received {:releasing, ^pid, _, _}
    refute_received {:transition, ^pid, _, _}
  end

  @tag capture_log: true
  test "a killed session cannot release the consumer's exclusive sink or replay into its replacement" do
    grants = :ets.new(:sink, [:set, :protected])
    first = @example["status"]["session_epoch"]
    next = String.duplicate("8", 32)
    stream = String.duplicate("9", 32)
    true = :ets.insert_new(grants, {:sink, first})
    observer = self()

    owner =
      spawn(fn ->
        receive do
          {:begin, pid} ->
            {:ok, _} = Session.control(pid, request(1, "open"))
            send(observer, {:interrupted, Session.control(pid, request(2, "start"))})
        end
      end)

    on_exit(fn -> Process.exit(owner, :kill) end)
    old = options(owner, :blocked)
    pid = start_supervised!(Session.child_spec(%{old | guard: guard(grants, first)}))
    session = Process.monitor(pid)
    send(owner, {:begin, pid})
    assert_receive {:transition, ^pid, "start", worker}, 1000
    pending = Process.monitor(worker)
    Process.exit(pid, :kill)
    assert_receive {:DOWN, ^session, :process, ^pid, :killed}, 1000
    assert_receive {:DOWN, ^pending, :process, ^worker, :killed}, 1000
    assert_receive {:interrupted, {:error, %{"code" => "source_lost"}}}, 1000
    refute_received {:release, ^pid, _}
    refute_received {:transition, _, _, _}

    replacement =
      options(self(), :normal)
      |> Map.put(:guard, guard(grants, next))
      |> put_in([:initial_status, "session_epoch"], next)
      |> put_in([:initial_status, "streams", Access.at(0), "stream_epoch"], stream)

    open = Map.put(request(1, "open"), "expected_session_epoch", next)
    denied = start_supervised!(Session.child_spec(replacement))
    assert {:error, %{"code" => "unauthorized"}} = Session.control(denied, open)
    assert [{:sink, ^first}] = :ets.lookup(grants, :sink)
    refute_received {:transition, _, _, _}

    # This application owns a local sink with no external process or remote tail.
    # Only its owner can replace the grant after observing both deaths.
    true = :ets.delete_object(grants, {:sink, first})
    true = :ets.insert_new(grants, {:sink, next})
    fresh = start_supervised!(Session.child_spec(replacement))
    assert {:error, %{"code" => "stale_epoch"}} = Session.control(fresh, request(1, "open"))
    assert {:ok, _} = Session.control(fresh, open)
    assert {:error, %{"code" => "stale_epoch"}} = Session.control(fresh, request(2, "start"))
    refute_received {:transition, _, _, _}
    start = Map.put(request(2, "start"), "expected_session_epoch", next)
    assert {:ok, result} = Session.control(fresh, start)
    assert {:ok, ^result} = Session.control(fresh, start)
    assert_receive {:transition, ^fresh, "start", _}
    refute_received {:transition, _, _, _}

    stale = Map.put(@example["frame"], "payload", <<0, 3>>)
    assert {:error, %{"code" => "stale_epoch"}} = Session.send_frame(fresh, stale)
    refute_received {:sample, _, _}
    assert :ok = Session.send_frame(fresh, Map.put(stale, "stream_epoch", stream))
    assert_receive {:sample, ^fresh, 3}

    assert {:ok, _} =
             Session.control(fresh, Map.put(request(3, "close"), "expected_session_epoch", next))

    assert_receive {:release, ^fresh, true}
  end

  defp guard(grants, epoch) do
    fn _ ->
      case :ets.lookup(grants, :sink) do
        [{:sink, ^epoch}] -> {:ok, "one sink", 1_500_000}
        _ -> :denied
      end
    end
  end
end
